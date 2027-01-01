defmodule RiichiAdvanced.RoomState do
  alias RiichiAdvanced.GameState.Actions, as: Actions
  alias RiichiAdvanced.GameState.Game, as: Game
  alias RiichiAdvanced.GameState.Rules, as: Rules
  alias RiichiAdvanced.ModLoader, as: ModLoader
  alias RiichiAdvanced.ModLoader.ModState, as: ModState
  alias RiichiAdvanced.Utils, as: Utils
  use GenServer
  require Logger

  defmodule RoomPlayer do
    defstruct [
      nickname: nil,
      id: "",
      session_id: nil,
      seat: nil
    ]
  end

  defmodule Room do
    @initial_textarea """
    # check out the documentation link above to see how this works!

    set wall, ["1m", "1m", "1m", "1m", "2m", "2m", "2m", "2m", "3m", "3m", "3m", "3m", "4m", "4m", "4m", "4m", "5m", "5m", "5m", "5m", "6m", "6m", "6m", "6m", "7m", "7m", "7m", "7m", "8m", "8m", "8m", "8m", "9m", "9m", "9m", "9m",
               "1p", "1p", "1p", "1p", "2p", "2p", "2p", "2p", "3p", "3p", "3p", "3p", "4p", "4p", "4p", "4p", "5p", "5p", "5p", "5p", "6p", "6p", "6p", "6p", "7p", "7p", "7p", "7p", "8p", "8p", "8p", "8p", "9p", "9p", "9p", "9p",
               "1s", "1s", "1s", "1s", "2s", "2s", "2s", "2s", "3s", "3s", "3s", "3s", "4s", "4s", "4s", "4s", "5s", "5s", "5s", "5s", "6s", "6s", "6s", "6s", "7s", "7s", "7s", "7s", "8s", "8s", "8s", "8s", "9s", "9s", "9s", "9s"]

    set starting_tiles, 13

    on after_turn_change do
      if no_tiles_remaining do ryuukyoku else draw end
    end

    define_auto_button auto_sort,
      display_name: "A",
      desc: "Automatically sort your hand.",
      enabled_at_start: true
      do
        sort_hand
      end

    define_button pair,
      display_name: "Pair",
      show_when: not_our_turn
        and not_no_tiles_remaining
        and someone_else_just_discarded
        and call_available,
      call: [[0]]
      do
        call
        change_turn("self")
      end

    set interruptible_actions, ["play_tile", "draw", "advance_turn"]
    """
    def initial_textarea, do: @initial_textarea
    defstruct [
      # params
      ruleset: nil,
      room_code: nil,
      # pids
      supervisor: nil,
      exit_monitor: nil,

      # control variables
      error: nil,

      # state
      rules_ref: nil,
      seats: %{},
      available_seats: [],
      players: %{},
      shuffle: false,
      private: true,
      starting: false,
      started: false,
      disabled: false,
      display_name: "",
      mods: %{},
      presets: [],
      selected_preset_ix: nil,
      categories: [],
      tutorial_link: nil,
      rules_pid: nil,
      rules_text: %{},
      rules_text_order: [],
      textarea: [Delta.Op.insert(@initial_textarea)],
      textarea_deltas: [[Delta.Op.insert(@initial_textarea)]],
      textarea_delta_uuids: [[]],
      textarea_version: 0,
      scoring_test: false,
    ]
  end

  def start_link(init_data) do
    IO.puts("Room supervisor PID is #{inspect(self())}")
    GenServer.start_link(
      __MODULE__,
      %Room{
        room_code: Keyword.get(init_data, :room_code),
        ruleset: Keyword.get(init_data, :ruleset)
      },
      name: Keyword.get(init_data, :name))
  end

  def init(state) do
    IO.puts("Room state PID is #{inspect(self())}")

    # lookup pids of the other processes we'll be using
    [{supervisor, _}] = Utils.registry_lookup("room", state.ruleset, state.room_code)
    [{exit_monitor, _}] = Utils.registry_lookup("exit_monitor_room", state.ruleset, state.room_code)

    # read in the last cached ruleset
    ruleset_json = case RiichiAdvanced.Cache.get({:cache_rulesets, state.room_code}) do
      {:ok, nil} when state.ruleset == "custom" -> Room.initial_textarea()
      {:ok, nil} -> ModState.load_ruleset(state.ruleset, state.room_code) |> ModState.extract_json()
      {:ok, ruleset_json_or_majs} when ruleset_json_or_majs != nil -> ruleset_json_or_majs
    end

    # parse the ruleset now, in order to get the list of eligible mods
    state = if state.ruleset != "custom" do
      case Rules.load_rules(ruleset_json, state.ruleset) do
        {:ok, rules_ref} -> Map.put(state, :rules_ref, rules_ref)
        {:error, msg}    -> show_error(state, msg)
      end
    else state end
    rules_ref = state.rules_ref

    # we start with default_mods, but if we're coming back to this screen, load the last mod setup instead
    starting_mods = case RiichiAdvanced.Cache.get({:cache_mods, state.ruleset, state.room_code}) do
      {:ok, nil}  -> Rules.get(rules_ref, "default_mods", [])
      {:ok, mods} -> mods
    end
    {mods, categories} = Rules.parse_available_mods(Rules.get(rules_ref, "available_mods", []), starting_mods)
    presets = Rules.get(rules_ref, "available_presets", [])

    # calculate available_seats
    available_seats = case Rules.get(rules_ref, "num_players", 4) do
      1 -> [:east]
      2 -> [:east, :west]
      3 -> [:east, :south, :west]
      4 -> [:east, :south, :west, :north]
    end

    # replace ruleset_json with default if ruleset doesn't exist
    # because modloader gives "{}" if ruleset doesn't exist
    ruleset_json = if String.trim(ruleset_json) == "{}" do Room.initial_textarea() else ruleset_json end

    config_majs = ModLoader.get_config_majs(state.ruleset, state.room_code)

    # put params and process ids into state
    state = Map.merge(state, %Room{
      available_seats: available_seats,
      seats: Map.new(available_seats, &{&1, nil}),
      ruleset: state.ruleset,
      room_code: state.room_code,
      rules_ref: rules_ref,
      error: state.error,
      supervisor: supervisor,
      exit_monitor: exit_monitor,
      display_name: Rules.get(rules_ref, "display_name", if state.ruleset == "custom" do "Custom" else state.ruleset end),
      mods: mods,
      presets: presets,
      selected_preset_ix: nil,
      categories: categories,
      tutorial_link: if state.ruleset == "custom" do
        "https://github.com/EpicOrange/riichi_advanced/blob/main/documentation/documentation.md"
      else
        Rules.get(rules_ref, "tutorial_link", nil)
      end,
      textarea: if state.ruleset == "custom" do
        [Delta.Op.insert(ruleset_json)] # could be majs as well
      else
        [Delta.Op.insert(config_majs)]
      end,
    })

    # initialize rules tabs
    state = start_update_rules_task(state)

    # change behavior if a game is running
    state = case Utils.registry_lookup("game_state", state.ruleset, state.room_code) do
      [{game_state, _}] ->
        # remove the occupied seats from the menu
        existing_room_players = GenServer.call(game_state, :get_room_players)
        state = Map.update!(state, :seats, &Map.merge(&1, existing_room_players))
        # disable room settings
        state = Map.put(state, :disabled, true)
        state
      _ -> state
    end

    # check if a lobby exists. if so, notify the lobby that this room now exists
    case Utils.registry_lookup("lobby_state", state.ruleset, "") do
      [{lobby_state, _}] -> GenServer.cast(lobby_state, {:update_room_state, state.room_code, state})
      _                  -> nil
    end

    {:ok, state}
  end

  def put_seat(state, seat, val), do: Map.update!(state, :seats, &Map.put(&1, seat, val))
  def update_seat(state, seat, fun), do: Map.update!(state, :seats, &Map.update!(&1, seat, fun))
  def update_seats(state, fun), do: Map.update!(state, :seats, &Map.new(&1, fn {seat, player} -> {seat, fun.(player)} end))
  def update_seats_by_seat(state, fun), do: Map.update!(state, :seats, &Map.new(&1, fn {seat, player} -> {seat, fun.(seat, player)} end))
  
  def show_error(state, message) do
    state = Map.update!(state, :error, fn err -> if err == nil do message else err <> "\n\n" <> message end end)
    state = broadcast_state_change(state)
    state
  end

  def get_enabled_mods(state) do
    Map.get(state, :mods, %{})
    |> Enum.filter(fn {_mod, opts} -> opts.enabled end)
    |> Enum.sort_by(fn {_mod, opts} -> {opts.order, opts.index} end)
    |> Enum.map(fn {mod, opts} -> if Enum.empty?(opts.config) do mod else
        %{name: mod, config: Map.new(opts.config, fn {name, config} -> {name, config.value} end)}
      end end)
  end

  def set_preset(state, ix) do
    # disable all mods
    state = for {mod_name, mod} <- state.mods, mod.enabled, mod.category != "Global", reduce: state do
      state -> toggle_mod(state, mod_name, false)
    end
    # enable mods in the preset
    enabled_mods = case ix do
      {i, j} ->
        preset = state.presets |> Enum.at(i)
        if not Enum.empty?(preset["subvariants"]) do
          Enum.at(preset["subvariants"], j, %{})
        else preset end
      _ -> %{}
    end
    |> Map.get("enabled_mods", [])
    |> Enum.flat_map(&case &1 do
      %{"name" => _mod_name, "config" => _mod_config} -> [&1]
      mod_name when is_binary(mod_name) -> [%{"name" => mod_name, "config" => %{}}]
      _ ->
        IO.puts("Invalid mod config #{inspect(&1)}")
        []
    end)
    state = for %{"name" => mod_name, "config" => mod_config} <- enabled_mods, Map.has_key?(state.mods, mod_name), reduce: state do
      state -> 
        state = toggle_mod(state, mod_name, true)
        state = update_in(state.mods[mod_name].config, &Map.reject(&1, fn {_name, config} -> Map.has_key?(config, :override) end))
        for {config_name, config_value} <- mod_config, reduce: state do
          state -> change_mod_config(state, mod_name, config_name, {:value, config_value})
        end
    end

    # set selected preset index
    state = Map.put(state, :selected_preset_ix, ix)

    state
  end

  def toggle_mod(state, mod_name, enabled) do
    state = Map.put(state, :selected_preset_ix, nil)
    if get_in(state.mods[mod_name]) == nil do
      Logger.error("WARNING: cannot find mod #{inspect(mod_name)}")
      state
    else
      state = put_in(state.mods[mod_name].enabled, enabled)
      if enabled do
        # enable dependencies and disable conflicting mods
        state = for dep <- state.mods[mod_name].deps, Map.has_key?(state.mods, dep), reduce: state do
          state -> put_in(state.mods[dep].enabled, true)
        end
        for conflict <- state.mods[mod_name].conflicts, reduce: state do
          state ->
            # conflicts can either be a mod id, or a category name
            if Map.has_key?(state.mods, conflict) do
              put_in(state.mods[conflict].enabled, false)
            else
              # is a category, disable all mods of the same category (except this one)
              for {id, mod} <- state.mods, reduce: state do
                state when id == mod_name -> state
                state when mod.category == conflict -> put_in(state.mods[id].enabled, false)
                state -> state
              end
            end
        end
      else
        # disable dependent mods
        for {dep, opts} <- state.mods, mod_name in opts.deps, reduce: state do
          state -> put_in(state.mods[dep].enabled, false)
        end
      end
    end
  end

  def change_mod_config(state, mod_name, name, ix_or_value)
  def change_mod_config(state, mod_name, name, {:value, value}) do
    # this case is only used when loading a preset, which can set values beyond allowed ranges
    if is_map(get_in(state.mods[mod_name].config[name])) do
      put_in(state.mods[mod_name].config[name].value, value)
    else
      put_in(state.mods[mod_name].config[name], %{:value => value, "values" => [value]})
    end
  end
  def change_mod_config(state, mod_name, name, ix) when is_integer(ix) do
    state = Map.put(state, :selected_preset_ix, nil)
    values = state.mods[mod_name].config[name]["values"]
    # verify input
    if is_integer(ix) and ix >= 0 and ix < length(values) do
      put_in(state.mods[mod_name].config[name].value, Enum.at(values, ix, state.mods[mod_name].config[name]["default"]))
    else state end
  end

  def toggle_category(state, category_name) do
    mods = Enum.filter(state.mods, fn {_mod_name, mod} -> mod.category == category_name end)
    enable = Enum.all?(mods, fn {_mod_name, mod} -> not mod.enabled end)
    for {mod_name, mod} <- mods, mod.enabled != enable, reduce: state do
      state -> toggle_mod(state, mod_name, enable)
    end
  end

  def import_mods(state, mods) do
    for {mod_name, _mod} <- state.mods, reduce: state do
      state ->
        case Enum.find(mods, fn mod -> mod == mod_name or (is_map(mod) and Map.get(mod, :name, Map.get(mod, "name")) == mod_name) end) do
          nil                           ->
            # we're not loading this mod, so give each config the default value
            state = put_in(state.mods[mod_name].enabled, false)
            state = update_in(state.mods[mod_name].config, &Map.new(&1, fn {config_name, config} -> {config_name, Map.put(config, :value, Map.get(config, "default", Enum.at(config["values"], 0)))} end))
            state
          mod_name_to_load when is_binary(mod_name_to_load) ->
            # we're not changing the config for this mod, so give each config the default value
            state = put_in(state.mods[mod_name].enabled, true)
            state = update_in(state.mods[mod_name].config, &Map.new(&1, fn {config_name, config} -> {config_name, Map.put(config, :value, Map.get(config, "default", Enum.at(config["values"], 0)))} end))
            state
          %{"name" => _mod_name_to_load, "config" => config_to_load} ->
            # we're setting the config for this mod, so first delete all
            # :override configs (those come from default mods, set in rules.ex)
            # and then write config_to_load
            state = put_in(state.mods[mod_name].enabled, true)
            state = update_in(state.mods[mod_name].config, &Map.reject(&1, fn {_config_name, config} -> Map.has_key?(config, :override) end))
            state = update_in(state.mods[mod_name].config, &Map.new(config_to_load, fn {config_name, config_value} -> {config_name, Map.get(&1, config_name, %{"values" => [config_value], override: true}) |> Map.put(:value, config_value)} end))
            state
          %{name: _mod_name_to_load, config: config_to_load} ->
            # same as above
            state = put_in(state.mods[mod_name].enabled, true)
            state = update_in(state.mods[mod_name].config, &Map.reject(&1, fn {_config_name, config} -> Map.has_key?(config, :override) end))
            state = update_in(state.mods[mod_name].config, &Map.new(config_to_load, fn {config_name, config_value} -> {config_name, Map.get(&1, config_name, %{"values" => [config_value], override: true}) |> Map.put(:value, config_value)} end))
            state
        end
    end
    |> start_update_rules_task()
  end

  def reset_mods_to_default(state) do
    import_mods(state, Rules.get(state.rules_ref, "default_mods", []))
  end

  def randomize_mods(state) do
    random_mods = Rules.get(state.rules_ref, "available_mods", [])
    |> Enum.filter(&is_map/1)
    |> Enum.map(& &1["id"])
    random_mods = Enum.take_random(random_mods, Integer.floor_div(length(random_mods), 2))
    for {mod_name, _mod} <- state.mods, reduce: state do
      state ->
        state = toggle_mod(state, mod_name, mod_name in random_mods)
        state = update_in(state.mods[mod_name].config, &Map.new(&1, fn {config_name, config} -> {config_name, Map.put(config, :value, Map.get(config, "values") |> Enum.random())} end))
        state
    end
  end

  def broadcast_state_change(state) do
    # IO.puts("broadcast_state_change called")
    RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> "-room:" <> state.room_code, "state_updated", %{"state" => state})
    state
  end

  def broadcast_rules_change(state) do
    # IO.puts("broadcast_rules_change called")
    topic = if state.scoring_test do "scoringtest" else state.ruleset end
    RiichiAdvancedWeb.Endpoint.broadcast(topic <> "-room:" <> state.room_code, "rules_updated", %{"rules_ref" => state.rules_ref})
    state
  end

  def broadcast_textarea_change(state, {from_version, version, uuids, deltas}) do
    # IO.puts("broadcast_textarea_change called")
    if version > from_version do
      RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> "-room:" <> state.room_code, "textarea_updated", %{"from_version" => from_version, "version" => version, "uuids" => uuids, "deltas" => deltas})
    end
    state
  end

  def handle_call({:new_player, pid, session_id, nickname}, _from, state) do
    GenServer.call(state.exit_monitor, {:new_player, pid, session_id})
    nickname = if nickname != "" do nickname else "player" <> String.slice(session_id, 10, 4) end
    state = put_in(state.players[session_id], %RoomPlayer{nickname: nickname, id: session_id, session_id: session_id})
    IO.puts("Player #{session_id} joined room #{state.room_code} for ruleset #{state.ruleset}")
    state = broadcast_state_change(state)
    {:reply, [state], state}
  end

  def handle_call({:delete_player, session_id}, _from, state) do
    state = update_seats(state, fn player -> if player == nil or player.id == session_id do nil else player end end)
    {_, state} = pop_in(state.players[session_id])
    IO.puts("Player #{session_id} exited #{state.room_code} for ruleset #{state.ruleset}")
    state = if Enum.empty?(state.players) do
      # all players have left, shutdown
      # check if a lobby exists. if so, notify the lobby that this room no longer exists
      case Utils.registry_lookup("lobby_state", state.ruleset, "") do
        [{lobby_state, _}] -> GenServer.cast(lobby_state, {:delete_room, state.room_code})
        _                  -> nil
      end
      IO.puts("Stopping room #{state.room_code} for ruleset #{state.ruleset}")
      DynamicSupervisor.terminate_child(RiichiAdvanced.RoomSessionSupervisor, state.supervisor)
      state
    else
      state = broadcast_state_change(state)
      state
    end
    {:reply, :ok, state}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  def handle_call(:export_mods, _from, state) do
    {:reply, get_enabled_mods(state), state}
  end

  # collaborative textarea

  def handle_call(:get_textarea, _from, state) do
    {:reply, {state.textarea_version, state.textarea}, state}
  end

  def handle_call({:update_textarea, client_version, uuids, client_deltas}, _from, state) do
    version_diff = state.textarea_version - client_version
    missed_deltas = Enum.take(state.textarea_deltas, version_diff)
    missed_delta_uuids = Enum.take(state.textarea_delta_uuids, version_diff)
    others_deltas = Enum.zip(missed_deltas, missed_delta_uuids)
    |> Enum.reject(fn {_delta, uuid_list} -> Enum.any?(uuid_list, fn uuid -> uuid in uuids end) end)
    |> Enum.map(fn {delta, _uuid_list} -> delta end)

    client_delta = Enum.at(client_deltas, -1, [])
    transformed_delta = others_deltas |> Enum.reverse() |> Enum.reduce(client_delta, &Delta.transform(&1, &2, true))
    returned_deltas = [transformed_delta | missed_deltas] |> Enum.reverse()
    # IO.puts("""
    #   #{client_version} => #{state.textarea_version+1}
    #   Given the client delta #{inspect(client_delta)}
    #   and the missed deltas #{inspect(missed_deltas)}
    #   where others contributed #{inspect(others_deltas)}
    #   we transform the client delta into #{inspect(transformed_delta)}
    #   and return #{inspect(returned_deltas)}
    # """)

    returned_uuids = [uuids | missed_delta_uuids] |> Enum.reverse()
    state = if not Enum.empty?(client_delta) do
      state = Map.update!(state, :textarea_version, & &1 + 1)
      state = Map.update!(state, :textarea_deltas, &[transformed_delta | &1])
      state = Map.update!(state, :textarea_delta_uuids, &[uuids | &1])
      state = Map.update!(state, :textarea, &Delta.compose(&1, transformed_delta))
      state
    else state end
    change = {client_version, state.textarea_version, returned_uuids, returned_deltas}
    state = broadcast_textarea_change(state, change)
    if state.textarea_version > 100 do
      GenServer.cast(self(), :delta_compression)
    end
    {:reply, :ok, state}
  end

  def update_rules_task(state, self) do
    ruleset_json = ModState.load_ruleset(state.ruleset, state.room_code)
    |> ModState.prepend_mods(get_enabled_mods(state))
    |> ModState.extract_json()
    # we do not need to add config here
    # parse the ruleset
    case Rules.load_rules(ruleset_json, state.ruleset) do
      {:ok, rules_ref} ->
        :ets.setopts(rules_ref, {:heir, self, :no_extra_info})
        game_state = %Game{rules_ref: rules_ref, rules_text: %{}, rules_text_order: [], game_active: true}
        |> Actions.trigger_event("after_initialization", %{seat: :east})
        # the return value will be handled in handle_info for :load_rules below
        # scoringtest will ignore this, instead doing everything after inheriting the ets table instead
        {:load_rules, %{
          available_seats: game_state.available_seats,
          rules_text: game_state.rules_text,
          rules_text_order: game_state.rules_text_order,
        }}
      {:error, msg}    ->
        show_error(state, msg)
        {:load_rules, %{}}
    end
  end

  def start_update_rules_task(state) do
    if state.ruleset != "custom" do
      if state.rules_pid != nil do Task.shutdown(state.rules_pid, 5000) end
      self = self()
      state = Map.put(state, :rules_pid, Task.async(fn -> update_rules_task(state, self) end))
      state
    else state end
  end

  def handle_info({_ref, {:load_rules, rules}}, state) do
    if state.rules_pid != nil do Task.shutdown(state.rules_pid, 5000) end
    state = Map.merge(state, rules)
    |> Map.put(:rules_pid, nil)
    |> broadcast_state_change()
    {:noreply, state}
  end

  # :DOWN is sent when task crashes
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    if pid == state.rules_pid do
      {:noreply, Map.put(state, :rules_pid, nil)}
    else {:noreply, state} end
  end

  # :"ETS-TRANSFER" is sent when we inherit a new rules_ref
  def handle_info({:"ETS-TRANSFER", rules_ref, _from_pid, _extra}, state) do
    # IO.puts("Dropping old rules_ref (length #{String.length(Rules.get(state.rules_ref, :ruleset_json, "{}"))})")
    if state.rules_ref != nil do :ets.delete(state.rules_ref) end
    state = %{state | rules_ref: rules_ref}
    # IO.puts("Adding new rules_ref (length #{String.length(Rules.get(state.rules_ref, :ruleset_json, "{}"))})")
    state = broadcast_rules_change(state)
    {:noreply, state}
  end

  def handle_info(msg, state) do
    Logger.error("Room state got unknown message: #{inspect(msg)}")
    {:noreply, state}
  end

  def handle_cast(:delta_compression, state) do
    state = Map.put(state, :textarea_version, 0)
    compressed = state.textarea_deltas
    |> Enum.reverse()
    |> Delta.compose_all()
    state = Map.put(state, :textarea_deltas, [compressed])
    state = Map.update!(state, :textarea_delta_uuids, fn uuids -> [uuids |> Enum.take(99) |> Enum.concat()] end)
    state = Map.put(state, :textarea, compressed)
    change = {-1, 0, state.textarea_delta_uuids, state.textarea_deltas}
    state = broadcast_textarea_change(state, change)
    {:noreply, state}
  end

  def handle_cast({:sit, session_id, seat}, state) do
    state = if state.seats[seat] == nil or state.seats[seat].session_id == session_id do
      # first, get up
      state = update_seats(state, fn player -> if player == nil or player.id == session_id do nil else player end end)
      # then sit
      state = put_in(state.players[session_id].seat, seat)
      state = put_seat(state, seat, state.players[session_id])
      IO.puts("Player #{session_id} sat in seat #{seat}")
      state
    else state end
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:toggle_private, enabled}, state) do
    state = Map.put(state, :private, enabled)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:toggle_shuffle_seats, enabled}, state) do
    state = Map.put(state, :shuffle, enabled)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:set_preset, ix}, state) do
    state = set_preset(state, ix)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast({:toggle_mod, mod_name, enabled}, state) do
    state = toggle_mod(state, mod_name, enabled)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast({:change_mod_config, mod_name, name, ix}, state) do
    state = change_mod_config(state, mod_name, name, ix)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast({:toggle_category, category_name}, state) do
    state = toggle_category(state, category_name)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast(:reset_mods_to_default, state) do
    state = reset_mods_to_default(state)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast(:randomize_mods, state) do
    state = randomize_mods(state)
    state = broadcast_state_change(state)
    state = start_update_rules_task(state)
    {:noreply, state}
  end

  def handle_cast({:import_mods, mods}, state), do: {:noreply, import_mods(state, mods)}

  def handle_cast({:get_up, session_id}, state) do
    state = update_seats(state, fn player -> if player == nil or player.id == session_id do nil else player end end)
    state = put_in(state.players[session_id].seat, nil)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast(:start_game, state) do
    state = Map.put(state, :starting, true)
    state = broadcast_state_change(state)

    # for custom, config is just the submitted ruleset
    config = Enum.at(state.textarea, 0)["insert"]
    config = if config == nil do "" else config end

    # check for 4MB limit, and save if within limit
    state = if byte_size(config) <= 4 * 1024 * 1024 do
      if state.ruleset == "custom" do
        RiichiAdvanced.Cache.put({:cache_rulesets, state.room_code}, config)
      else
        RiichiAdvanced.Cache.put({:cache_configs, state.ruleset, state.room_code}, config)
      end
      state
    else
      show_error(state, "WARNING: ruleset too large (>4MB)!")
    end

    # get mods if any
    mods = if state.ruleset == "custom" do [] else get_enabled_mods(state) end

    # shuffle seats
    seat_map = if state.shuffle do Enum.shuffle(state.available_seats) else state.available_seats end
    |> Enum.zip(state.available_seats)
    |> Map.new()
    state = Map.update!(state, :seats, &Map.new(&1, fn
      {seat, nil}    -> {seat_map[seat], nil}
      {seat, player} -> {seat_map[seat], %{player | seat: seat_map[seat]}}
    end))

    # before starting the game supervisor, room_live needs to know about updated state.seats (in order to push the correct seat param)
    state = broadcast_state_change(state)

    reserved_seats = Map.new(state.players, fn {_id, player} -> {seat_map[player.seat], player.session_id} end)
    init_actions = [["vacate_room"]] ++ Enum.flat_map(state.players, fn {_id, player} -> [
      ["init_player", player.session_id, Atom.to_string(seat_map[player.seat])],
      ["fetch_messages", player.session_id]
    ] end) ++ [["initialize_game"]]
    args = [room_code: state.room_code, ruleset: state.ruleset, mods: mods, config: config, private: state.private, reserved_seats: reserved_seats, init_actions: init_actions, name: Utils.via_registry("game", state.ruleset, state.room_code)]
    game_spec = Supervisor.child_spec(%{
      id: {RiichiAdvanced.GameSupervisor, state.ruleset, state.room_code},
      start: {RiichiAdvanced.GameSupervisor, :start_link, [args]}
    }, restart: :temporary)
    # start a new game process, if it doesn't exist already
    state = case Utils.registry_lookup("game_state", state.ruleset, state.room_code) do
      [{_game_state, _}] ->
        state = Map.put(state, :started, true)
        state
      [] -> case DynamicSupervisor.start_child(RiichiAdvanced.GameSessionSupervisor, game_spec) do
        {:ok, _pid} ->
          IO.puts("Starting #{if state.private do "private" else "public" end} game session #{state.room_code}")
          state
        {:error, {:shutdown, error}} ->
          IO.puts("Error when starting game session #{state.room_code}")
          IO.inspect(error)
          state = Map.put(state, :starting, false)
          state
        {:error, {:already_started, _pid}} ->
          IO.puts("Already started game session #{state.room_code}")
          state = Map.put(state, :started, true)
          state
      end
    end
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast(:dismiss_error, state) do
    state = Map.put(state, :error, nil)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

end
