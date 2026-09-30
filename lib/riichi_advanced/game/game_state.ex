defmodule RiichiAdvanced.GameState do
  alias RiichiAdvanced.GameState.Actions, as: Actions
  alias RiichiAdvanced.GameState.American, as: American
  alias RiichiAdvanced.GameState.Buttons, as: Buttons
  alias RiichiAdvanced.GameState.Conditions, as: Conditions
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.GameState.Kyoku, as: Kyoku
  alias RiichiAdvanced.GameState.Rules, as: Rules
  alias RiichiAdvanced.GameState.Saki, as: Saki
  alias RiichiAdvanced.GameState.Scoring, as: Scoring
  alias RiichiAdvanced.GameState.Marking, as: Marking
  alias RiichiAdvanced.GameState.Log, as: Log
  alias RiichiAdvanced.Constants, as: Constants
  alias RiichiAdvanced.LobbyState.LobbyRoom, as: LobbyRoom
  alias RiichiAdvanced.Match, as: Match
  alias RiichiAdvanced.ModLoader, as: ModLoader
  alias RiichiAdvanced.ModLoader.ModState, as: ModState
  alias RiichiAdvanced.Riichi, as: Riichi
  alias RiichiAdvanced.RoomState.RoomPlayer, as: RoomPlayer
  alias RiichiAdvanced.Utils, as: Utils
  use GenServer
  require Logger

  defmodule Choice do
    defstruct [
      name: "skip",
      chosen_actions: [],
      chosen_called_tile: nil,
      chosen_call_choice: nil,
      chosen_saki_card: nil
    ]
  end

  defmodule PlayerCache do
    defstruct [
      saved_tile_behavior: %{}, # label => TileBehavior
      riichi_discard_indices: nil,
      playable_indices: [],
      closest_american_hands: [],

      # stores hand before being replaced by joker assignment
      orig_hand: [],
      orig_calls: [],
      orig_winning_tile: nil,
    ]
  end

  defmodule TileOrdering do
    defstruct [
      ordering: %{},
      ordering_r: %{},
      suit_ordering: %{},
      suit_ordering_r: %{},
    ]
  end

  defmodule TileBehavior do
    defstruct [
      # aliases is a map looking like this:
      # %{"3m": %{["example"] => MapSet.new([{:any, ["joker"]}])}}
      # this says that any tile with the "joker" attr can be treated as "3m" with the "example" attr
      aliases: %{},
      # mappings is kind of the reverse, %{joker tile with attributes => MapSet of tiles it can be used as}
      mappings: %{},
      tile_freqs: %{},
      ordering: %TileOrdering{},

      # we populate attrs in match definitions at initialization
      # and whenever we set tile aliases, we add the attrs in from_tiles
      # only these attrs are relevant for matching, which is what this field is used for
      attrs: MapSet.new(),
      all_tiles: MapSet.new(),
      base_tiles: MapSet.new(),
      encoded_joker_tiles: MapSet.new(),
      uuid: "",
      encoded_aliases: %{},
      encoded_mapping: %{},
      dismantle_calls: false,
    ]
    def remove_aliases(tile_behavior) do
      %{tile_behavior | aliases: %{}, mappings: %{}, encoded_aliases: %{}, uuid: Ecto.UUID.generate()}
    end
    def is_any_joker?(tile, tile_behavior) do
      Enum.any?(Map.get(tile_behavior.aliases, :any, %{}), fn {_attrs, aliases} ->
        Utils.has_matching_tile?([tile], aliases)
      end)
    end
    def is_joker?(tile, tile_behavior) do
      Enum.any?(tile_behavior.aliases, fn {_tile1, attrs_aliases} ->
        Enum.any?(attrs_aliases, fn {_attrs, aliases} ->
          Utils.has_matching_tile?([tile], aliases)
        end)
      end)
    end
    def hash(tile_behavior) do
      :erlang.phash2({tile_behavior.aliases, tile_behavior.ordering, tile_behavior.tile_freqs, tile_behavior.dismantle_calls})
    end
    # the idea is to move the most powerful jokers to the back so that remove_tile removes them last
    # power is just "is any-joker?", then size of its mapping, then number of attrs (more attrs = more specific jokers = should be in the back)
    def sort_by_joker_power(tiles, tile_behavior) do
      Enum.sort_by(tiles, fn to ->
        entry = Map.get(tile_behavior.mappings, to, MapSet.new())
        {MapSet.member?(entry, :any), MapSet.size(entry), length(Utils.get_attrs(to))}
      end)
    end
    # replace aliases with the assignment given by the joker solver
    def from_joker_assignment(tile_behavior, smt_hand, joker_assignment) do
      # first get a map from joker to a list of tiles it got assigned to
      new_aliases = joker_assignment
      |> Enum.map(fn {joker_ix, tile} -> {Enum.at(smt_hand, joker_ix), tile} end)
      |> Enum.group_by(fn {joker, _tile} -> joker end)
      |> Enum.map(fn {joker, tiles} -> {joker, Enum.map(tiles, fn {_joker, tile} -> tile end)} end)
      |> Enum.reduce(%{}, fn {from, to_tiles}, aliases ->
        from_tiles = MapSet.new([from])
        for to <- to_tiles, reduce: aliases do
          aliases ->
            {to, attrs} = Utils.to_attr_tile(to)
            Map.update(aliases, to, %{attrs => from_tiles}, fn from -> Map.update(from, attrs, from_tiles, &MapSet.union(&1, from_tiles)) end)
        end
      end)
      new_mappings = for {tile1, attrs_aliases} <- new_aliases, {attrs, aliases} <- attrs_aliases, tile2 <- aliases, reduce: %{} do
        ret ->
          new_tiles = MapSet.new([Utils.add_attr(tile1, attrs)])
          Map.update(ret, tile2, new_tiles, &MapSet.union(&1, new_tiles))
      end
      %{ tile_behavior | aliases: new_aliases, mappings: new_mappings, uuid: Ecto.UUID.generate() }
    end

    def set_tile_alias(tile_behavior, from_tiles, to_tiles) do
      %{aliases: aliases, mappings: mappings} = tile_behavior
      from_tiles = MapSet.new(from_tiles)
      to_tiles = MapSet.new(to_tiles)
      mappings = for from <- from_tiles, reduce: mappings do
        mappings -> Map.update(mappings, from, to_tiles, &MapSet.union(&1, to_tiles))
      end
      aliases = for to <- to_tiles, reduce: aliases do
        aliases ->
          {to, attrs} = Utils.to_attr_tile(to)
          Map.update(aliases, to, %{attrs => from_tiles}, fn from ->
            Map.update(from, attrs, from_tiles, &MapSet.union(&1, from_tiles))
          end)
      end
      attrs = Enum.flat_map(MapSet.union(from_tiles, to_tiles), fn {_tile, attrs} -> attrs; _ -> [] end)
      |> Enum.map(&String.replace_leading(&1, "_", ""))
      %{tile_behavior |
        aliases: aliases,
        mappings: mappings,
        attrs: MapSet.union(tile_behavior.attrs, MapSet.new(attrs)),
        uuid: Ecto.UUID.generate()
      }
    end

    # convert the MapSets in the aliases definition into lists,
    # since MapSets cannot cross rustler's NIF boundary
    def remove_alias_mapsets(aliases) do
      Map.new(aliases, fn {tile, attrs_aliases} ->
        {tile, Map.new(attrs_aliases, fn {attrs, aliases} ->
          {attrs, Enum.to_list(aliases)}
        end)}
      end)
    end
    # undoes the above
    def restore_alias_mapsets(aliases) do
      Map.new(aliases, fn {tile, attrs_aliases} ->
        {tile, Map.new(attrs_aliases, fn {attrs, aliases} ->
          {attrs, MapSet.new(aliases)}
        end)}
      end)
    end
    def remove_mapping_mapsets(mapping) do
      Map.new(mapping, fn {tile, mappings} ->
        {tile, Enum.to_list(mappings)}
      end)
    end
    # undoes the above
    def restore_mapping_mapsets(mapping) do
      Map.new(mapping, fn {tile, mappings} ->
        {tile, MapSet.new(mappings)}
      end)
    end
  end

  defmodule Player do
    # ensure this stays at or below 32 keys (currently 30)
    defstruct [
      # persistent
      score: 0,
      start_score: 0, # score at start of round, used in logs
      nickname: nil,
      # working (reset every round)
      hand: [],
      draw: [],
      pond: [],
      discards: [],
      calls: [],
      aside: [],
      buttons: [],
      button_choices: %{},
      auto_buttons: [],
      call_buttons: %{},
      choice: nil,
      deferred_context_actions: [],
      big_text: "",
      status: MapSet.new(),
      counters: %{},
      riichi_stick: false,
      hand_revealed: false,
      num_scryed_tiles: 0, # counting from live wall onward
      declared_yaku: nil,
      last_discard: nil, # for animation purposes and to avoid double discarding
      ready: false,
      ai_thinking: false,
      responsibilities: %{}, # an entry %{seat => [yaku]} means if this player wins, `seat` must pay for `yaku`
      tile_behavior: %TileBehavior{},
      cache: %PlayerCache{},
    ]
  end

  defmodule Game do
    defstruct [
      # params
      ruleset: nil,
      room_code: nil,
      mods: nil,
      config: nil,
      private: true,
      reserved_seats: nil,
      init_actions: nil,
      # pids
      supervisor: nil,
      mutex: nil,
      smt_solver: nil,
      ai_supervisor: nil,
      exit_monitor: nil,
      play_tile_debounce: nil,
      play_tile_debouncers: nil,
      big_text_debouncers: nil,
      timer_debouncer: nil,
      east: nil,
      south: nil,
      west: nil,
      north: nil,
      messages_states: Map.new([:east, :south, :west, :north], fn seat -> {seat, nil} end),
      calculate_playable_indices_pids: Map.new([:east, :south, :west, :north], fn seat -> {seat, nil} end),
      get_visible_waits_pid: nil,
      calculate_closest_american_hands_pid: nil,
      get_best_minefield_hand_pid: nil,
      # remember to edit :put_state if you change anything above

      # control variables
      available_seats: [:east, :south, :west, :north],
      game_active: false,
      visible_screen: nil,
      error: nil,
      round_result: nil,
      winners: %{},
      winner_seats: [],
      winner_index: 0,
      delta_scores: %{},
      delta_scores_reason: nil,
      next_dealer: nil,
      timer: 0,
      log_loading_mode: false, # disables pause and doesn't notify players/ai on state change
      log_seeking_mode: false, # disables round change on round end
      event_depth: 0, # max 20

      # persistent game state (not reset on new round)
      ref: "",
      players: Map.new([:east, :south, :west, :north], fn seat -> {seat, %Player{}} end),
      rules_ref: nil,
      rules_text: %{},
      rules_text_order: [],
      interruptible_actions: %{},
      wall: [],
      kyoku: 0,
      honba: 0,
      pot: 0,
      log_state: %{log: []},
      call_stack: [], # call stack limit is 10 for now
      block_events: false, # for tutorials
      forced_events: nil, # for tutorials
      last_event: nil, # for tutorials

      # working game state (reset on new round)
      # (these are all reset manually, so if you add a new one go to initialize_new_round to reset it)
      turn: :east,
      awaiting_discard: true, # prevent double discards
      dice: [],
      wall_index: 0,
      dead_wall_index: 0,
      haipai: [],
      actions: [],
      dead_wall: [],
      atop_wall: %{},
      reversed_turn_order: false,
      reserved_tiles: [],
      revealed_tiles: [],
      saved_revealed_tiles: %{},
      max_revealed_tiles: 0,
      drawn_reserved_tiles: [],
      named_scryed_tiles: [],
      tags: %{},
      marking: Map.new([:east, :south, :west, :north], fn seat -> {seat, []} end),
      txns: [],
    ]
  end

  def start_link(init_data) do
    # IO.puts("Game supervisor PID is #{inspect(self())}")
    GenServer.start_link(
      __MODULE__,
      %Game{
        supervisor: Keyword.get(init_data, :supervisor),
        room_code: Keyword.get(init_data, :room_code),
        ruleset: Keyword.get(init_data, :ruleset),
        mods: Keyword.get(init_data, :mods, []),
        config: Keyword.get(init_data, :config, nil),
        private: Keyword.get(init_data, :private, true),
        reserved_seats: Keyword.get(init_data, :reserved_seats, %{}),
        init_actions: Keyword.get(init_data, :init_actions, []),
        rules_ref: Keyword.get(init_data, :rules_ref, nil),
      },
      name: Keyword.get(init_data, :name))
  end

  defp debounce_worker(debouncers, delay, id, message, seat \\ nil) do
    message = if seat == nil do message else {message, seat} end
    DynamicSupervisor.start_child(debouncers, %{
      id: id,
      start: {Debounce, :start_link, [{GenServer, :cast, [self(), message]}, delay]},
      type: :worker,
      restart: :transient
    })
  end

  def init(state) do
    # IO.puts("Game state PID is #{inspect(self())}")

    # lookup pids of the other processes we'll be using
    [{debouncers, _}] = Utils.registry_lookup("debouncers", state.ruleset, state.room_code)
    [{mutex, _}] = Utils.registry_lookup("mutex", state.ruleset, state.room_code)
    [{ai_supervisor, _}] = Utils.registry_lookup("ai_supervisor", state.ruleset, state.room_code)
    [{exit_monitor, _}] = Utils.registry_lookup("exit_monitor", state.ruleset, state.room_code)
    [{smt_solver, _}] = Utils.registry_lookup("smt_solver", state.ruleset, state.room_code)

    # initialize all debouncers
    {:ok, play_tile_debouncer_east} = debounce_worker(debouncers, 100, :play_tile_debouncer_east, :reset_play_tile_debounce, :east)
    {:ok, play_tile_debouncer_south} = debounce_worker(debouncers, 100, :play_tile_debouncer_south, :reset_play_tile_debounce, :south)
    {:ok, play_tile_debouncer_west} = debounce_worker(debouncers, 100, :play_tile_debouncer_west, :reset_play_tile_debounce, :west)
    {:ok, play_tile_debouncer_north} = debounce_worker(debouncers, 100, :play_tile_debouncer_north, :reset_play_tile_debounce, :north)
    {:ok, big_text_debouncer_east} = debounce_worker(debouncers, 1500, :big_text_debouncer_east, :reset_big_text, :east)
    {:ok, big_text_debouncer_south} = debounce_worker(debouncers, 1500, :big_text_debouncer_south, :reset_big_text, :south)
    {:ok, big_text_debouncer_west} = debounce_worker(debouncers, 1500, :big_text_debouncer_west, :reset_big_text, :west)
    {:ok, big_text_debouncer_north} = debounce_worker(debouncers, 1500, :big_text_debouncer_north, :reset_big_text, :north)
    {:ok, timer_debouncer} = debounce_worker(debouncers, 1000, :timer_debouncer, :tick_timer)
    play_tile_debouncers = %{
      :east => play_tile_debouncer_east,
      :south => play_tile_debouncer_south,
      :west => play_tile_debouncer_west,
      :north => play_tile_debouncer_north
    }
    big_text_debouncers = %{
      :east => big_text_debouncer_east,
      :south => big_text_debouncer_south,
      :west => big_text_debouncer_west,
      :north => big_text_debouncer_north
    }

    # put params, debouncers, and process ids into state
    state = Map.merge(state, %Game{
      supervisor: state.supervisor,
      ruleset: state.ruleset,
      room_code: state.room_code,
      mods: state.mods,
      config: state.config,
      private: state.private,
      reserved_seats: state.reserved_seats,
      init_actions: state.init_actions,
      rules_ref: state.rules_ref,
      mutex: mutex,
      smt_solver: smt_solver,
      ai_supervisor: ai_supervisor,
      exit_monitor: exit_monitor,
      play_tile_debounce: %{:east => false, :south => false, :west => false, :north => false},
      play_tile_debouncers: play_tile_debouncers,
      big_text_debouncers: big_text_debouncers,
      timer_debouncer: timer_debouncer
    })

    # if not passed in a rules_ref, read in the ruleset
    state = case state.rules_ref do
      _ when state.ruleset == "custom" ->
        ruleset_json = ModState.load_ruleset("custom", state.room_code) |> ModState.extract_json()
        case Rules.load_rules(ruleset_json, state.ruleset) do
          {:ok, rules_ref} -> Map.put(state, :rules_ref, rules_ref)
          {:error, msg}    -> show_error(state, msg)
        end
      nil ->
        mods = Map.get(state, :mods, [])
        ruleset_json = ModState.load_ruleset(state.ruleset)
        |> ModState.prepend_mods(mods)
        |> ModState.extract_json()

        # cache mods if that was successful
        if not Enum.empty?(mods) do
          # IO.puts("Caching mods for room #{state.room_code} ruleset #{state.ruleset}: #{inspect(mods, limit: :infinity)}")
          RiichiAdvanced.Cache.put({:cache_mods, state.ruleset, state.room_code}, mods)
        end

        ruleset_json = if state.config != nil do
          try do
            ruleset_json = ModLoader.strip_comments(ruleset_json)
            {query, defs} = ModLoader.convert_to_jq_defs(ModLoader.strip_comments(state.config))
            mods = (Enum.reverse(defs.post_mods ++ defs.requires))
            |> Enum.uniq()
            |> Enum.take(-10)
            ModState.extract_json(%ModState{
              ruleset_json: ruleset_json,
              ruleset_jq: [{"config", query}],
              mods: mods
            }, no_cache: true)
          rescue
            err ->
              IO.puts("Failed to load config:\n#{state.config}\nError was #{inspect(err)}")
              ruleset_json
          end
        else ruleset_json end

        case Rules.load_rules(ruleset_json, state.ruleset) do
          {:ok, rules_ref} -> Map.put(state, :rules_ref, rules_ref)
          {:error, msg}    -> show_error(state, msg)
        end
      _ -> state
    end

    state = Map.put(state, :available_seats, case Rules.get(state.rules_ref, "num_players", 4) do
      1 -> [:east]
      2 -> [:east, :west]
      3 -> [:east, :south, :west]
      4 -> [:east, :south, :west, :north]
    end)
    state = Map.put(state, :players, Map.new(state.available_seats, fn seat -> {seat, %Player{}} end))
    state = Log.init_log(state)

    # initialize player state
    initial_score = Rules.get(state.rules_ref, "initial_score", 0)
    state = update_players(state, &%{ &1 | score: initial_score, start_score: initial_score })

    # generate a UUID
    state = Map.put(state, :ref, Ecto.UUID.generate())

    # run init actions
    state = run_init_actions(state)

    # run after_initialization actions
    state = Actions.trigger_event(state, "after_initialization", %{seat: state.turn})

    # terminate game if no one joins in 15 minutes
    # (also effectively serves as a 15 minute timeout for exunit tests)
    :timer.apply_after(900_000, GenServer, :cast, [self(), :terminate_game_if_empty])

    {:ok, state}
  end

  def run_init_actions(state) do
    for action <- state.init_actions, reduce: state do
      state -> case action do
        ["vacate_room" | _opts] ->
          RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> "-room:" <> state.room_code, "vacate_room", nil)
          state
        ["initialize_tutorial" | _opts] ->
          state = Map.put(state, :forced_events, [])
          state = Map.put(state, :block_events, true)
          state
        ["init_player" | opts] ->
          session_id = Enum.at(opts, 0, nil)
          seat = Enum.at(opts, 1, "east")
          GenServer.cast(self(), {:init_player, session_id, seat})
          state
        ["fetch_messages" | opts] ->
          session_id = Enum.at(opts, 0, nil)
          GenServer.cast(self(), {:fetch_messages, session_id})
          state
        ["initialize_game" | opts] ->
          # this should happen after init_player calls (which populates state.reserved_seats)
          session_id = Enum.at(opts, 0, nil)
          log = Enum.at(opts, 1, nil)

          # run before_start actions
          state = Actions.trigger_event(state, "before_start", %{seat: state.turn})

          state = initialize_new_round(state, log)

          state = if log == nil do
            # add AI after initialization
            GenServer.cast(self(), {:fill_empty_seats_with_ai, false})
            state
          else
            # save session id as east reserved seat
            # this is so when log_control_state sends :load_log_control_state
            # we can relay it to the log_live with this session id
            put_in(state.reserved_seats, %{east: session_id})
          end

          state
        ["set_log_seeking_mode" | opts] ->
          log_seeking_mode = Enum.at(opts, 0, false)
          Map.put(state, :log_seeking_mode, log_seeking_mode)
        ["set_log_loading_mode" | opts] ->
          log_loading_mode = Enum.at(opts, 0, false)
          Map.put(state, :log_loading_mode, log_loading_mode)
        ["put_state", new_state] ->
          IO.puts("Restoring state for " <> Utils.to_registry_name("game_state", state.ruleset, state.room_code) <> " with #{Conditions.num_remaining_draws(state)} tiles left")
          :timer.apply_after(5000, GenServer, :cast, [self(), {:fill_empty_seats_with_ai, true}])
          merge_state(state, new_state)
        _ ->
          IO.puts("Unknown init action #{inspect(action)}")
          state
      end
    end
  end

  def update_player(state, seat, fun), do: Map.update!(state, :players, &Map.update!(&1, seat, fun))
  def update_players(state, fun), do: Map.update!(state, :players, &Map.new(&1, fn {seat, player} -> {seat, fun.(player)} end))
  def update_players_by_seat(state, fun), do: Map.update!(state, :players, &Map.new(&1, fn {seat, player} -> {seat, fun.(seat, player)} end))
  # TODO replace calls to this last one with either update_players or update_players_by_seat
  def update_all_players(state, fun), do: Map.update!(state, :players, &Map.new(&1, fn {seat, player} -> {seat, if seat in state.available_seats do fun.(seat, player) else player end} end))
  
  def get_last_action(state), do: Enum.at(state.actions, 0)
  def get_last_call_action(state), do: state.actions |> Enum.drop_while(fn action -> action.action != :call end) |> Enum.at(0)
  def get_last_discard_action(state), do: state.actions |> Enum.drop_while(fn action -> action.action != :discard end) |> Enum.at(0)
  def update_action(state, seat, action, opts \\ %{}), do: Map.update!(state, :actions, &[opts |> Map.put(:seat, seat) |> Map.put(:action, action) | &1])
  def clear_actions(state), do: Map.put(state, :actions, [])
  def get_last_call(state) do
    last_call_action = get_last_call_action(state)
    if last_call_action != nil do
      {last_call_action.call_name, [last_call_action.called_tile | last_call_action.other_tiles]}
    else nil end
  end

  def show_error(state, message) do
    state = Map.update!(state, :error, fn err -> if err == nil do message else err <> "\n\n" <> message end end)
    state = broadcast_state_change(state)
    state
  end

  def translate(state, string) do
    case Rules.get(state.rules_ref, "translations") do
      nil -> string
      translations -> Map.get(translations, string, string)
    end
  end

  @log_nicknames ["A", "B", "C", "D"]

  def initialize_new_round(state, kyoku_log \\ nil) do
    # t = System.os_time(:millisecond)
    {state, hands, scores} = if kyoku_log == nil do

      # initialize wall
      wall_tiles = Enum.map(Rules.get(state.rules_ref, "wall", []), &Utils.to_tile(&1))

      # check that there are no nil tiles
      state = wall_tiles
      |> Enum.zip(Rules.get(state.rules_ref, "wall", []))
      |> Enum.filter(fn {result, _orig} -> result == nil end)
      |> Enum.reduce(state, fn {_result, orig}, state -> show_error(state, "#{inspect(orig)} is not a valid wall tile!") end)

      # shuffle wall
      wall = Enum.shuffle(wall_tiles)
      starting_tiles = Rules.get(state.rules_ref, "starting_tiles", 0)
      # wall_index = Map.values(hands) |> Enum.map(&Kernel.length/1) |> Enum.sum()
      wall_index = starting_tiles * length(state.available_seats)

      # rig the wall as the gods command
      wall = if Debug.debug() do Debug.set_wall(wall) else wall end

      # "starting_hand" debug key
      rig_starting_hand = case Rules.get(state.rules_ref, "starting_hand") do
        nil -> []
        starting_hands ->
          for {seat, starting_hand} <- starting_hands, reduce: [] do
            rig_starting_hand ->
              start_index = case seat do
                "east"  -> 0
                "south" -> starting_tiles
                "west"  -> if length(state.available_seats) == 2 do starting_tiles else starting_tiles * 2 end
                "north" -> starting_tiles * 3
                _       -> nil
              end
              rig = if seat != nil do
                starting_hand
                |> Enum.map(&Utils.to_tile/1)
                |> Enum.with_index()
                |> Enum.map(fn {tile, i} -> {start_index + i, tile} end)
              else [] end
              rig ++ rig_starting_hand
          end
      end

      # "starting_draws" debug key
      rig_starting_draws = case Rules.get(state.rules_ref, "starting_draws") do
        nil -> []
        starting_draws ->
          starting_draws
          |> Enum.map(&Utils.to_tile/1)
          |> Enum.with_index()
          |> Enum.map(fn {tile, i} -> {wall_index + i, tile} end)
      end

      # "starting_dead_wall" debug key
      rig_dead_wall = case Rules.get(state.rules_ref, "starting_dead_wall") do
        nil -> []
        starting_dead_wall ->
          starting_dead_wall
          |> Enum.map(&Utils.to_tile/1)
          |> Enum.with_index()
          |> Enum.map(fn {tile, i} ->
            reverse_parity = if rem(i, 2) == 0 do -1 else 1 end
            {length(wall) - i - 1 + reverse_parity, tile}
          end)
      end

      # swap tiles so that the specified tiles are at the specified indices
      rig_spec = rig_starting_hand ++ rig_starting_draws ++ rig_dead_wall
      wall = if not Enum.empty?(rig_spec) do
        rig_spec = Map.new(rig_spec)
        {wall, _tiles} =  for i <- length(wall)-1..0//-1, reduce: {[], Enum.shuffle(wall -- Map.values(rig_spec))} do
          {wall, tiles} -> cond do
            Map.has_key?(rig_spec, i) -> {[rig_spec[i] | wall], tiles}
            not Enum.empty?(tiles) -> with [tile | tiles] <- tiles, do: {[tile | wall], tiles}
            true -> {wall, []}
          end
        end
        wall
      else wall end

      # wall is now built
      if Enum.frequencies(wall) != Enum.frequencies(wall_tiles) do
        missing = wall_tiles -- wall
        extra = wall -- wall_tiles
        if length(missing) < 20 or length(extra) < 20 do
          IO.puts("Warning: rigged wall:\n- is missing these tiles: #{inspect(missing)}\n- is extra these tiles: #{inspect(extra)}")
        end
      end

      # distribute haipai
      hands = Map.new([:east, :south, :west, :north], &{&1, []})
      hands = if Debug.debug() do Debug.set_starting_hand(wall) else
        if starting_tiles > 0 do
          tiles = [
            Enum.slice(wall, 0..(starting_tiles-1)),
            Enum.slice(wall, starting_tiles..(starting_tiles*2-1)),
            Enum.slice(wall, (starting_tiles*2)..(starting_tiles*3-1)),
            Enum.slice(wall, (starting_tiles*3)..(starting_tiles*4-1))
          ]
          Map.merge(hands, Enum.zip(state.available_seats, tiles) |> Map.new())
        else hands end
      end

      # build dead wall
      dead_wall_length = Rules.get(state.rules_ref, "initial_dead_wall_length", 0)
      {wall, dead_wall} = if dead_wall_length > 0 do
        Enum.split(wall, -dead_wall_length)
      else {wall, []} end
      revealed_tiles = Rules.get(state.rules_ref, "revealed_tiles", [])
      max_revealed_tiles = Rules.get(state.rules_ref, "max_revealed_tiles", 0)

      state = state
      |> Map.put(:wall, wall)
      |> Map.put(:haipai, hands)
      |> Map.put(:dead_wall, dead_wall)
      |> Map.put(:wall_index, wall_index)
      |> Map.put(:dead_wall_index, 0)
      |> Map.put(:revealed_tiles, revealed_tiles)
      |> Map.put(:saved_revealed_tiles, %{})
      |> Map.put(:max_revealed_tiles, max_revealed_tiles)
      |> Map.put(:named_scryed_tiles, [])

      # reserve some tiles in the dead wall
      reserved_tiles = Rules.get(state.rules_ref, "reserved_tiles", [])
      state = if length(reserved_tiles) > 0 and length(reserved_tiles) <= dead_wall_length do
        state 
        |> Map.put(:reserved_tiles, reserved_tiles)
        |> Map.put(:drawn_reserved_tiles, [])
      else
        state = state
        |> Map.put(:reserved_tiles, [])
        |> Map.put(:drawn_reserved_tiles, [])
        if length(reserved_tiles) > dead_wall_length do
          show_error(state, "length of \"reserved_tiles\" should not exceed \"initial_dead_wall_length\"!")
        else state end
      end

      # roll dice
      num_dice = Rules.get(state.rules_ref, "num_dice", 2)
      num_dice = max(2, num_dice)
      num_dice = min(10, num_dice)
      # "starting_dice" debug key
      dice = case Rules.get(state.rules_ref, "starting_dice") do
        [die | _] = dice when is_number(die) -> dice
        _ -> [
          Rules.get(state.rules_ref, "die1", :rand.uniform(6)),
          Rules.get(state.rules_ref, "die2", :rand.uniform(6))
        ] ++ Enum.map(2..(num_dice - 2)//1, fn _ -> :rand.uniform(6) end)
      end

      state = Map.put(state, :dice, dice)

      scores = Map.new(state.players, fn {seat, player} -> {seat, player.score} end)

      {state, hands, scores}
    else
      hands = Enum.zip(state.available_seats, kyoku_log["players"])
      |> Map.new(fn {seat, player} -> {seat, player["haipai"] |> Enum.map(&Utils.to_tile/1) |> Utils.sort_tiles()} end)
      wall = Map.get(hands, :east, [])
          ++ Map.get(hands, :south, [])
          ++ Map.get(hands, :west, [])
          ++ Map.get(hands, :north, [])
          ++ kyoku_log["wall"]
      |> Enum.map(&Utils.to_tile/1)
      wall_index = Map.values(hands) |> Enum.map(&Kernel.length/1) |> Enum.sum()

      # reconstruct dead wall
      dead_wall = Enum.zip(kyoku_log["uras"], kyoku_log["doras"])
      |> Enum.flat_map(fn {a, b} -> [a, b] end)
      |> Enum.reverse()
      dead_wall = dead_wall ++ ([-2, -1, -4, -3] |> Enum.map(&Enum.at(kyoku_log["kan_tiles"], &1)) |> Enum.reject(&is_nil/1))
      |> Enum.map(&Utils.to_tile/1)
      reserved_tiles = Rules.get(state.rules_ref, "reserved_tiles", [])
      revealed_tiles = Rules.get(state.rules_ref, "revealed_tiles", [])
      max_revealed_tiles = Rules.get(state.rules_ref, "max_revealed_tiles", 0)

      state = state
      |> Map.put(:wall, wall)
      |> Map.put(:haipai, hands)
      |> Map.put(:dead_wall, dead_wall)
      |> Map.put(:wall_index, wall_index)
      |> Map.put(:dead_wall_index, 0)
      |> Map.put(:reserved_tiles, reserved_tiles)
      |> Map.put(:revealed_tiles, revealed_tiles)
      |> Map.put(:saved_revealed_tiles, %{})
      |> Map.put(:max_revealed_tiles, max_revealed_tiles)
      |> Map.put(:drawn_reserved_tiles, [])
      |> Map.put(:named_scryed_tiles, [])

      scores = kyoku_log["players"]
      |> Enum.zip(state.available_seats)
      |> Map.new(fn {player_obj, seat} -> {seat, player_obj["points"]} end)

      # set other variables that log contains
      state = state
      |> Map.put(:kyoku, kyoku_log["kyoku"])
      |> Map.put(:pot, kyoku_log["riichi_sticks"] * 1000)
      |> Map.put(:honba, kyoku_log["honba"])
      |> Map.put(:dice, [kyoku_log["die1"], kyoku_log["die2"]])
      # give each player a name A B C D
      state = for {seat, nickname} <- Enum.zip(state.available_seats, @log_nicknames), reduce: state do
        state -> update_in(state.players[seat].nickname, fn _ -> nickname end)
      end

      {state, hands, scores}
    end

    # initialize other constants
    persistent_statuses = Rules.get(state.rules_ref, "persistent_statuses", [])
    persistent_counters = Rules.get(state.rules_ref, "persistent_counters", [])
    persistent_tags = Rules.get(state.rules_ref, "persistent_tags", [])
    initial_auto_buttons = for {name, auto_button} <- Rules.get(state.rules_ref, "auto_buttons", []) do
      start = Map.get(auto_button, "enabled_at_start", false) and not state.log_seeking_mode
      default = if Map.get(auto_button, "persistent", false) == true do nil else start end
      {name, auto_button["desc"], start, default}
    end

    # reset player state
    tile_freqs = Enum.frequencies(state.wall ++ state.dead_wall)
    state = state
    |> update_all_players(&%Player{
        score: scores[&1],
        start_score: scores[&1],
        nickname: &2.nickname,
        hand: hands[&1],
        auto_buttons: if length(&2.auto_buttons) > 0 do
            Enum.map(&2.auto_buttons, fn
              {name, desc, enabled, nil}      -> {name, desc, enabled, nil}
              {name, desc, _enabled, default} -> {name, desc, default, default}
            end)
          else initial_auto_buttons end,
        status: MapSet.filter(&2.status, fn status -> status in persistent_statuses end),
        counters: Enum.filter(&2.counters, fn {counter, _amt} -> counter in persistent_counters end) |> Map.new(),
        tile_behavior: %TileBehavior{
          tile_freqs: tile_freqs,
          attrs: Rules.get(state.rules_ref, :all_attrs, []),
        }
      })
    |> Map.put(:atop_wall, %{})
    |> Map.put(:actions, [])
    |> Map.put(:reversed_turn_order, false)
    |> Map.put(:game_active, true)
    |> Map.put(:turn, nil) # so that change_turn detects a turn change
    |> Map.put(:round_result, nil)
    |> Map.put(:winners, %{})
    |> Map.put(:winner_seats, [])
    |> Map.put(:winner_index, 0)
    |> Map.put(:delta_scores, %{})
    |> Map.put(:delta_scores_reason, nil)
    |> Map.put(:next_dealer, nil)
    |> Map.update!(:tags, &Enum.filter(&1, fn {tag, _tiles} -> tag in persistent_tags end) |> Map.new())
    |> Map.put(:marking, Map.new(state.available_seats, fn seat -> {seat, []} end))
    |> Map.put(:txns, [])
    # initialize marking
    state = Marking.initialize_marking(state)

    # initialize log
    state = Log.initialize_new_round(state)

    # initialize saki if needed
    state = if Rules.get(state.rules_ref, "enable_saki_cards", false) do Saki.initialize_saki(state) else state end
    
    # start the game with interrupts disabled
    state = Map.put(state, :interruptible_actions, %{})
    state = Actions.change_turn(state, Riichi.get_east_player_seat(state.kyoku, state.available_seats))

    # run after_start actions
    state = Actions.trigger_event(state, "after_start", %{seat: state.turn})

    # "starting_calls" debug key
    state = case Rules.get(state.rules_ref, "starting_calls") do
      nil -> state
      starting_calls ->
        for {seat, calls} <- starting_calls, reduce: state do
          state ->
            calls = Enum.map(calls, fn [name, call] -> {name, Enum.map(call, fn tile -> Utils.to_tile(tile) end)} end)
            call_tiles = Enum.flat_map(calls, &Utils.call_to_tiles/1)
            update_player(state, String.to_existing_atom(seat), &%{ &1 | hand: Enum.drop(&1.hand, -length(call_tiles)), calls: calls })
        end
    end

    # initialize interruptible actions
    # we only do this after running change_turn and after_start, so that their actions can't be interrupted
    interruptible_actions = Map.new(Rules.get(state.rules_ref, "interruptible_actions", []) |> Enum.uniq(), fn action -> {action, 100} end)
    |> Map.merge(Rules.get(state.rules_ref, "interrupt_levels", %{}))
    state = Map.put(state, :interruptible_actions, interruptible_actions)

    # ensure playable_indices is populated after the after_start actions
    # but before recalculating buttons (marking restrictions might depend on playable_indices)
    state = broadcast_state_change(state, true)

    # recalculate buttons at the start of the game
    state = Buttons.recalculate_buttons(state)

    notify_ai_new_round(state)

    # IO.puts("initialize_new_round: #{inspect(System.os_time(:millisecond) - t)} ms")

    state
  end

  def has_unskippable_button?(state, seat) do
    buttons = Rules.get(state.rules_ref, "buttons", %{})
    not Enum.empty?(state.players[seat].call_buttons)
    or
    Enum.any?(state.players[seat].buttons, fn button_name ->
      buttons[button_name] != nil and Conditions.check_cnf_condition(state, Map.get(buttons[button_name], "unskippable", false), %{seat: seat})
    end)
  end

  def is_playable?(state, seat, tile, ignore_buttons? \\ false) do
    tile != nil
    and (ignore_buttons? or not has_unskippable_button?(state, seat))
    and not Utils.has_attr?(tile, ["no_discard"])
    and if Rules.has_key?(state.rules_ref, "play_restrictions") do
      Enum.all?(Rules.get(state.rules_ref, "play_restrictions"), fn [tile_spec, cond_spec] ->
        not Riichi.tile_matches(tile_spec, %{seat: seat, tile: tile, players: state.players})
        or not Conditions.check_cnf_condition(state, cond_spec, %{seat: seat, tile: tile})
        # not (Riichi.tile_matches(tile_spec, %{seat: seat, tile: tile, players: state.players}) |> IO.inspect(label: inspect({1, seat, tile, cond_spec})))
        # or (not Conditions.check_cnf_condition(state, cond_spec, %{seat: seat, tile: tile}) |> IO.inspect(label: inspect({2, seat, tile, cond_spec})))
      end)
    else true end

    # # debug version
    # if tile == nil do
    #   IO.puts("#{seat} cannot play tile #{inspect(tile)} because it is nil")
    #   false
    # else if not ignore_buttons? and has_unskippable_button?(state, seat) do
    #   IO.puts("#{seat} cannot play tile #{inspect(tile)} because they have an unskippable button")
    #   false
    # else if Utils.has_attr?(tile, ["no_discard"]) do
    #   IO.puts("#{seat} cannot play tile #{inspect(tile)} because it is no_discard")
    #   false
    # else if Rules.has_key?(state.rules_ref, "play_restrictions") do
    #   ret = Enum.find(Rules.get(state.rules_ref, "play_restrictions"), fn [tile_spec, cond_spec] ->
    #     Riichi.tile_matches(tile_spec, %{seat: seat, tile: tile, players: state.players})
    #     and Conditions.check_cnf_condition(state, cond_spec, %{seat: seat, tile: tile})
    #     # not (Riichi.tile_matches(tile_spec, %{seat: seat, tile: tile, players: state.players}) |> IO.inspect(label: inspect({1, seat, tile, cond_spec})))
    #     # or (not Conditions.check_cnf_condition(state, cond_spec, %{seat: seat, tile: tile}) |> IO.inspect(label: inspect({2, seat, tile, cond_spec})))
    #   end)
    #   if ret != nil do
    #     IO.puts("#{seat} cannot play tile #{inspect(tile)} because it matches the condition #{inspect(ret)}")
    #     false
    #   else true end
    # else true end end end end
  end

  defp _reindex_hand(hand, from, to) do
    if from < length(hand) do
      {l1, [tile | r1]} = Enum.split(hand, from)
      {l2, r2} = Enum.split(l1 ++ r1, to)
      l2 ++ [tile] ++ r2
    else hand end
  end

  def is_named_tile(state, tile_name) do
    cond do
      is_binary(tile_name) and tile_name in state.reserved_tiles -> true
      Utils.is_tile(tile_name) -> true
      is_integer(tile_name) -> true
      is_atom(tile_name) -> true
      true -> false
    end
  end
  
  def from_named_tile(state, context \\ %{}, tile_name) do
    cond do
      tile_name == "tile" -> context.tile
      tile_name == "tile2" -> context.tile2
      is_binary(tile_name) and tile_name in state.reserved_tiles ->
        case Enum.find_index(state.reserved_tiles, fn name -> name == tile_name end) do
          nil -> nil # not possible...
          ix  -> Enum.at(state.dead_wall, -ix-1)
        end
      is_binary(tile_name) and Map.has_key?(state.tags, tile_name) ->
        Map.get(state.tags, tile_name, MapSet.new()) |> Enum.at(0)
      Utils.is_tile(tile_name) -> Utils.to_tile(tile_name)
      is_binary(tile_name)
          and Map.has_key?(context, :seat)
          and Map.has_key?(state.players[context.seat].counters, tile_name) ->
        Enum.at(state.dead_wall, state.players[context.seat].counters[tile_name])
      is_integer(tile_name) -> Enum.at(state.dead_wall, tile_name, Enum.at(state.wall, tile_name + length(state.dead_wall)))
      is_atom(tile_name) -> tile_name
      true ->
        IO.puts("Unknown tile name #{inspect(tile_name)}")
        tile_name
    end
  end

  # TODO replace these calls
  def notify_ai(_state) do
    # IO.puts("Notifying ai")
    # IO.inspect(Process.info(self(), :current_stacktrace))
    GenServer.cast(self(), :notify_ai)
  end
  def notify_ai_new_round(_state) do
    GenServer.cast(self(), :notify_ai_new_round)
  end
  def notify_ai_marking(_state, seat) do
    GenServer.cast(self(), {:notify_ai_marking, seat})
  end
  def notify_ai_call_buttons(_state, seat) do
    GenServer.cast(self(), {:notify_ai_call_buttons, seat})
  end
  def notify_ai_declare_yaku(_state, seat) do
    GenServer.cast(self(), {:notify_ai_declare_yaku, seat})
  end

  def get_revealed_tiles(state) do
    Enum.map(state.revealed_tiles, &from_named_tile(state, &1))
  end

  def get_scryed_tiles(state, seat) do
    if not Enum.empty?(state.named_scryed_tiles) do
      state.named_scryed_tiles
      |> Enum.map(&from_named_tile(state, %{seat: seat}, &1))
    else
      Enum.slice(state.wall, state.wall_index, state.players[seat].num_scryed_tiles)
    end
  end

  def replace_revealed_tile(state, index, tile) do
    tile_spec = Enum.at(state.revealed_tiles, index)
    cond do
      is_integer(tile_spec)    -> update_in(state.dead_wall, &List.replace_at(&1, tile_spec, tile))
      Utils.is_tile(tile_spec) -> update_in(state.revealed_tiles, &List.replace_at(&1, index, tile))
      true                     ->
        GenServer.cast(self(), {:show_error, "Unknown revealed tile spec: #{inspect(tile_spec)}"})
        state
    end
  end

  def get_winning_tile(state, seat, :draw) do
    if get_last_discard_action(state) == nil
        and Enum.empty?(state.players[seat].calls)
        and get_in(state, [Access.key(:winners, %{}), Access.key(seat, %{}), Access.key(:winning_tile, nil)]) == nil do
      # it's tenhou, or we moved draw into hand, either way return nil
      nil
    else
      # take the first drawn tile, or nil if there is none
      Enum.at(state.players[seat].draw, 0, nil)
    end
  end
  def get_winning_tile(state, _seat, :discard) do
    # take the last discarder's last discarded tile, or nil if there is none
    # (don't use last_discarder_action.tile, since that lacks attrs)
    last_discarder_action = get_last_discard_action(state)
    last_discarder = if last_discarder_action != nil do
      last_discarder_action.seat
    else
      Utils.get_prev_player_turn(state.turn, state.available_seats)
    end
    Enum.at(state.players[last_discarder].discards, -1)
  end
  def get_winning_tile(state, _seat, :second_discard) do
    # take the last discarder's last discarded tile, or nil if there is none
    # (don't use last_discarder_action.tile, since that lacks attrs)
    last_discarder_action = get_last_discard_action(state)
    if last_discarder_action != nil do
      last_discarder = last_discarder_action.seat
      Enum.at(state.players[last_discarder].discards, -1)
    else nil end
  end
  def get_winning_tile(state, _seat, :call) do
    # return the last call's called tile
    # (don't use last_call_action.called_tile, since that lacks attrs)
    last_call_action = get_last_call_action(state)
    if last_call_action != nil do
      {_name, call} = Enum.at(state.players[last_call_action.seat].calls, -1)
      Enum.find(call, &Utils.same_tile(&1, last_call_action.called_tile))
    else nil end
  end
  def get_winning_tile(_state, _seat, win_source) do
    IO.inspect("get_winning_tile: win_source #{win_source} is not implemented yet")
    nil
  end

  def update_winning_tile(state, seat, :draw, fun) do
    # replace the first drawn tile
    # if no drawn tiles, just place a new one, unless it's nil
    update_in(state.players[seat].draw, fn
      [] ->
        ret = fun.(nil)
        if ret != nil do [ret] else [] end
      [draw | rest] -> [fun.(draw) | rest]
    end)
  end
  def update_winning_tile(state, _seat, :call, fun) do
    last_call_action = get_last_call_action(state)
    if last_call_action != nil do
      update_in(state.players[last_call_action.seat].calls, fn calls ->
        {name, call} = Enum.at(calls, -1)
        ix = Enum.find_index(call, &Utils.same_tile(&1, last_call_action.called_tile))
        if ix == nil do
          Logger.error("Tried to update winning called tile #{inspect(last_call_action.called_tile)} in call #{inspect(call)}, but none found")
        end
        updated_call = List.update_at(call, ix, fun)
        List.replace_at(calls, -1, {name, updated_call})
      end)
    else state end
  end
  def update_winning_tile(state, _seat, win_source, fun) do
    ix = case win_source do
      :discard -> -1
      :second_discard -> -2
      :worst_discard -> -1
    end
    last_discard_action = get_last_discard_action(state)
    if last_discard_action != nil do
      last_discarder = last_discard_action.seat
      state = update_in(state.players[last_discarder].discards, &List.update_at(&1, ix, fun))
      state = update_in(state.players[last_discarder].pond, &List.update_at(&1, ix, fun))
      state
    else
      # this branch is basically only used for tests, or by calculate_wait_label/3 below
      last_discarder = Utils.get_prev_player_turn(state.turn, state.available_seats)
      state = update_in(state.players[last_discarder].discards, fn _ -> [fun.(:"4x")] end)
      state = update_in(state.players[last_discarder].pond, fn _ -> [fun.(:"4x")] end)
      state
    end
  end

  def get_visible_tiles(state, seat \\ nil) do
    # construct all visible tiles
    visible_ponds = Enum.flat_map(state.players, fn {_seat, player} -> player.pond end)
    visible_calls = Enum.flat_map(state.players, fn {_seat, player} -> player.calls end) |> Enum.flat_map(&Utils.call_to_tiles/1) |> Enum.reject(&Utils.has_attr?(&1, ["concealed"]))
    visible_hands = Enum.flat_map(state.players, fn {dir, player} -> if player.hand_revealed or seat == dir do player.hand ++ player.draw else Enum.filter(player.hand ++ player.draw, fn tile -> Utils.has_attr?(tile, ["revealed"]) end) end end)
    visible_ponds ++ visible_calls ++ visible_hands
  end

  def calculate_wait_label(state, seat, wait, discard, index) do
    point_name = Rules.get(state.rules_ref, "score_calculation")["point_name"]
    point2_name = Rules.get(state.rules_ref, "score_calculation")["point2_name"]
    min_han = Rules.get(state.rules_ref, "constants", %{}) |> Map.get("min_points", 0)
    # pretend you have discarded that tile
    state = if discard != nil do
      state
      |> Actions.play_tile(seat, discard, index, true)
      |> Map.put(:log_loading_mode, true) # prevent pause actions running broadcast_state_change
      |> Actions.advance_turn()
    else state end
    get_score = fn state, win_source ->
      Scoring.seat_scores_points(state, point_name, min_han, 0, seat, [wait], win_source)
      or Scoring.seat_scores_points(state, point2_name, min_han, 0, seat, [wait], win_source)
    end
    cond do
      "furiten" in state.players[seat].status -> "Furiten" # hardcoded version of "Self-Draw" for riichi
      "atozuke" in state.players[seat].status -> "Atozuke" # hardcoded version of "Self-Draw" for riichi
      min_han > 0 and get_score.(update_winning_tile(state, state.turn, :discard, fn _ -> wait end), :discard) -> nil
      min_han > 0 and get_score.(update_winning_tile(state, seat, :draw, fn _ -> wait end), :draw) -> "Self-Draw"
      min_han > 0 -> if min_han > 1 do "Min #{min_han}" else "No Yaku" end
      true -> nil
    end
  end

  def get_visible_waits(state, seat, index) do
    player = state.players[seat]
    hand = player.hand ++ player.draw
    hand = if index != nil do List.delete_at(hand, index) else hand end
    calls = player.calls
    win_definitions = Rules.translate_match_definitions(state.rules_ref, Rules.get(state.rules_ref, "show_waits", %{}) |> Map.get("win_definitions", []))
    tile_behavior = player.tile_behavior
    visible_tiles = get_visible_tiles(state, seat) ++ get_revealed_tiles(state)
    Match.get_waits_and_ukeire(hand, calls, win_definitions, visible_tiles, tile_behavior)
    |> Enum.uniq_by(fn {wait, _ukeire} -> Utils.strip_attrs(wait, :invisible) end)
    |> Enum.sort_by(fn {wait, _ukeire} -> Constants.sort_value(wait) end)
    |> Enum.map(fn {wait, ukeire} -> {wait, ukeire, nil} end)
  end
  def get_visible_wait_labels(state, seat, index, visible_waits) do
    player = state.players[seat]
    hand = player.hand ++ player.draw
    discard = if index != nil do Enum.at(hand, index, nil) else nil end
    visible_waits
    |> Enum.map(fn {wait, ukeire, _} -> {wait, ukeire, calculate_wait_label(state, seat, wait, discard, index)} end)
  end

  def get_open_riichi_hands(state) do
    # if state.ruleset == "american" do
    #   # avoid helping anyone 3-shanten or better
    #   state.players
    #   |> Enum.filter(fn {_seat, player} ->
    #     hand_length = length(player.hand)
    #     player.cache.closest_american_hands
    #     |> Enum.any?(&hand_length - map_size(&1.pairing_r) <= 3)
    #   end)
    # else
      state.players
      |> Enum.filter(fn {_seat, player} -> player.hand_revealed end)
    # end
    |> Enum.map(fn {_seat, player} -> {player.hand, player.calls, player.tile_behavior} end)
  end

  def get_doras(state) do
    dora_indicators_map = Rules.get(state.rules_ref, "dora_indicators", %{})
    Enum.flat_map(state.revealed_tiles, fn named_tile ->
      dora_indicator = from_named_tile(state, %{}, named_tile)
      Map.get(dora_indicators_map, Utils.tile_to_string(dora_indicator), [])
      |> Enum.map(&Utils.to_tile/1)
    end)
  end

  def get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, tiles, max_results \\ 100) do
    # returns {yakuman, han, minipoints, hand}
    tile_behavior = state.players[seat].tile_behavior
    doras = get_doras(state)
    Enum.flat_map(tenpai_definitions, &Match.remove_match_definition(tiles, [], &1 ++ ["invert"], tile_behavior))
    |> Enum.take(max_results)
    |> Enum.uniq()
    |> Enum.map(fn [hand | _] ->
      state = update_player(state, seat, &%{ &1 | hand: hand, status: MapSet.new(["riichi"]) }) # avoid renhou
      # run before_win actions
      state = Actions.trigger_event(state, "before_win", %{seat: seat, win_source: :discard, silent: true})
      # run before_scoring actions
      state = Actions.trigger_event(state, "before_scoring", %{seat: seat, win_source: :discard, silent: true})
      {yaku, minipoints} = Scoring.get_yaku(state, seat, :any, :discard)
      # IO.inspect({yaku, hand})
      {han, yakuman} = Enum.split_with(yaku, fn {_name, value} -> Enum.at(value, 1) == "Han" end)
      han = Enum.map(han, fn {_name, value} -> value end) |> Enum.reduce([], &Scoring.add_yaku_values/2)
      yakuman = Enum.map(yakuman, fn {_name, value} -> value end) |> Enum.reduce([], &Scoring.add_yaku_values/2)
      {yakuman, han, minipoints, hand}
    end)
    |> Enum.max(&>=/2, fn ->
      # if no valid hand found, take all doras and then the most central tiles for safety
      hand = tiles
      |> Enum.sort_by(&{&1 in doras, Riichi.get_centralness(&1)})
      |> Enum.take(-hand_length)
      if length(hand) == hand_length do {0, 0, 0, hand} else {-1, -1, -1, []} end
    end)
  end

  def player_name(state, seat) do
    "#{Riichi.get_seat_wind(state.kyoku, seat, state.available_seats)} #{state.players[seat].nickname}"
  end

  def player_prefix(state, seat) do
    [
      %{text: "Player"},
      %{text: Riichi.get_seat_wind(state.kyoku, seat, state.available_seats) |> Atom.to_string()},
      %{bold: true, text: state.players[seat].nickname}
    ]
  end

  def push_message(state, message) do
    if not state.log_loading_mode do
      for {_seat, messages_states} <- state.messages_states, messages_states != nil, {_id, messages_state} <- messages_states do
        # IO.puts("Sending to #{inspect(messages_state)} the message #{inspect(message)}")
        GenServer.cast(messages_state, {:add_message, message})
      end
    end
  end

  def push_messages(state, messages) do
    if not state.log_loading_mode do
      for {_seat, messages_states} <- state.messages_states, messages_states != nil, {_id, messages_state} <- messages_states do
        # IO.puts("Sending to #{inspect(messages_state)} the messages #{inspect(messages)}")
        GenServer.cast(messages_state, {:add_messages, messages})
      end
    end
  end

  def send_async_tasks(state) do
    kill_all_tasks(state) # kill existing async calls

    # async calculate playable indices for current turn player
    GenServer.cast(self(), :calculate_playable_indices)
    # notify ai marking for all other players
    for seat <- state.available_seats, seat != state.turn, Marking.needs_marking?(state, seat) do
      notify_ai_marking(state, seat)
    end
    
    # async populate closest_american_hands for all players
    if state.ruleset == "american" do GenServer.cast(self(), {:calculate_closest_american_hands, state.available_seats}) end
  end

  def sync_calculate_playable_indices(state, seat \\ nil, ignore_buttons? \\ false) do
    seat = if seat == nil do state.turn else seat end
    player = state.players[seat]
    put_in(state.players[seat].cache.playable_indices,
      for {tile, ix} <- Enum.with_index(player.hand ++ player.draw), is_playable?(state, seat, tile, ignore_buttons?) do ix end)
  end

  def async_calculate_playable_indices(state, seat, ignore_buttons?) do
    if state.calculate_playable_indices_pids[seat] do
      Process.exit(state.calculate_playable_indices_pids[seat], :kill)
    end
    self = self()
    Task.start(fn ->
      player = state.players[seat]
      hand = player.hand ++ player.draw
      hand_hash = :erlang.phash2(hand)
      GenServer.cast(self, {:set_playable_indices, seat, hand_hash, for {tile, ix} <- Enum.with_index(hand), is_playable?(state, seat, tile, ignore_buttons?) do ix end})
    end)
  end

  def broadcast_state_change(state, postprocess \\ false) do
    if postprocess do send_async_tasks(state) end
    # IO.puts("broadcast_state_change called")
    RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> ":" <> state.room_code, "state_updated", %{"state" => state})
    # reset anim
    state = update_all_players(state, fn _seat, player -> %{ player | last_discard: nil } end)
    state
  end

  def play_sound(state, path, seat \\ nil) do
    if not state.log_loading_mode do
      RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> ":" <> state.room_code, "play_sound", %{"seat" => seat, "path" => path})
    end
  end

  def disconnect_ai(state, seat) do
    # if we're replacing an ai, shutdown the ai
    state = if is_pid(Map.get(state, seat)) do
      IO.puts("Stopping AI for #{seat}: #{inspect(Map.get(state, seat))}")
      DynamicSupervisor.terminate_child(state.ai_supervisor, Map.get(state, seat))
      Map.put(state, seat, nil)
    else state end
    state = broadcast_state_change(state)
    state
  end

  def kill_all_tasks(state) do
    for seat <- state.available_seats do
      if state.calculate_playable_indices_pids[seat] do
        Process.exit(state.calculate_playable_indices_pids[seat], :kill)
      end
    end
    if state.get_visible_waits_pid do
      Process.exit(state.get_visible_waits_pid, :kill)
    end
    if state.calculate_closest_american_hands_pid do
      Process.exit(state.calculate_closest_american_hands_pid, :kill)
    end
    if state.get_best_minefield_hand_pid do
      Process.exit(state.get_best_minefield_hand_pid, :kill)
    end
  end

  def check_forced_events(state, _event, callback) when state.forced_events == nil do
    case callback.(state, &{:ok, &1}) do
      {:ok, state} -> {:ok, broadcast_state_change(state)}
      {:error, state} -> {:error, state}
    end
  end
  def check_forced_events(state, event, callback) do
    if not state.block_events or event in state.forced_events do
      finalize = fn state ->
        state = if state.forced_events != nil and event in state.forced_events do
          state
          |> Map.put(:block_events, true)
          |> Map.put(:forced_events, [])
          |> Map.put(:last_event, event)
        else
          if Debug.debug_tutorial() do
            IO.puts("Allowed #{inspect(event)}; waiting for #{inspect(state.forced_events)}")
          end
          state
        end
        {:ok, state}
      end
      case callback.(state, finalize) do
        {:ok, state} -> {:ok, broadcast_state_change(state)}
        {:error, state} -> {:error, state}
      end
    else
      if Debug.debug_tutorial() do
        IO.puts("Blocked #{inspect(event)}; waiting for #{inspect(state.forced_events)}")
      end
      {:error, state}
    end
  end

  def figure_out_hand_tile_ix(_hand, _draw, nil, _tsumogiri?), do: {nil, nil}
  def figure_out_hand_tile_ix(hand, draw, ix, _tsumogiri?) when is_integer(ix) do
    hand_length = length(hand)
    tile = if ix < hand_length do Enum.at(hand, ix) else Enum.at(draw, ix - hand_length) end
    {tile, ix}
  end
  def figure_out_hand_tile_ix(hand, draw, tile, tsumogiri?) do
    tile = tile |> Utils.to_tile()
    if tsumogiri? do
      case Enum.find_index(draw, &Utils.same_tile(&1, tile)) do
        nil ->
          ix = Enum.find_index(hand, &Utils.same_tile(&1, tile))
          tile = if ix == nil do nil else Enum.at(hand, ix) end
          {tile, ix}
        ix  ->
          tile = if ix == nil do nil else Enum.at(draw, ix) end
          ix = length(hand) + ix
          {tile, ix}
      end
    else
      ix = Enum.find_index(hand, &Utils.same_tile(&1, tile))
      tile = if ix == nil do nil else Enum.at(hand, ix) end
      {tile, ix}
    end
  end

  def do_play_tile(state, seat, tile_or_index, tsumogiri? \\ false) do
    hand = state.players[seat].hand
    draw = state.players[seat].draw
    {tile, index} = figure_out_hand_tile_ix(hand, draw, tile_or_index, tsumogiri?)
    if index == nil do
      if Debug.debug_events() do
        IO.puts("do_play_tile: Cannot find tile #{inspect(tile_or_index)} in #{seat}'s hand #{inspect({state.players[seat].hand, state.players[seat].draw})} (tsumogiri? = #{inspect(tsumogiri?)})")
      end
      {:error, state}
    else
      check_forced_events(state, ["play_tile", Atom.to_string(seat), index], fn state, finalize ->
        can_discard = Actions.can_discard(state, seat)
        playable = is_playable?(state, seat, tile)
        # if not can_discard or not playable do
        #   IO.puts("#{seat} tried to play an unplayable tile: #{inspect{tile}}")
        # end
        if can_discard and playable and (state.play_tile_debounce[seat] == false or state.log_loading_mode) do
          state = Actions.temp_disable_play_tile(state, seat)
          # assume we're skipping our button choices
          state = update_player(state, seat, &%{ &1 | buttons: [], button_choices: %{}, call_buttons: %{}, choice: nil })
          actions = [["play_tile", tile, index], ["advance_turn"]]
          Actions.submit_actions(state, seat, "play_tile", actions)
          |> finalize.()
        else {:error, state} end
      end)
    end
  end
  def do_press_button(state, seat, button_name) do
    if seat not in state.available_seats or not Enum.member?(state.players[seat].buttons, button_name) do
      if Debug.debug_events() and button_name != "skip" do
        IO.puts("do_press_button: Cannot find button #{inspect(button_name)} in #{seat}'s buttons #{inspect({state.players[seat].buttons})}")
      end
      {:error, state}
    else
      check_forced_events(state, ["press_button", Atom.to_string(seat), button_name], fn state, finalize ->
        if Debug.debug_events() and button_name == "skip" do
          IO.puts("do_press_button: pressing skip for #{seat}'s buttons: #{inspect({state.players[seat].buttons})}")
        end
        Buttons.press_button(state, seat, button_name)
        |> finalize.()
      end)
    end
  end

  def handle_call({:link_player_socket, session_id, seat, spectator, nickname}, {from_pid, _}, state) do
    # make it call :delete_player if the pid goes down
    identifier = if spectator do session_id else seat end
    # initialize message state and exit monitor
    messages_state = Map.get(RiichiAdvanced.MessagesState.link_player_socket(from_pid, session_id), :messages_state, nil)
    GenServer.call(state.exit_monitor, {:new_player, from_pid, session_id})
    state = update_in(state.messages_states[identifier], &case &1 do
      nil -> %{session_id => messages_state}
      mss -> Map.put(mss, session_id, messages_state)
    end)

    if not spectator do
      push_message(state, %{hr: true})
      # tell everyone else if it's a new player
      if Map.get(state, seat, nil) == nil do
        push_message(state, %{text: "Player %{nickname} joined as %{seat}", vars: %{nickname: nickname || "", seat: Atom.to_string(seat)}})
      end

      # initialize the player
      state = Map.update!(state, seat, &case &1 do
        nil -> [session_id]
        ids -> if session_id in ids do ids else [session_id | ids] end
      end)
      state = update_player(state, seat, &%{ &1 | nickname: nickname })
      IO.puts("#{inspect(from_pid)} Player #{session_id} joined as #{seat}")

      # tell them about the replay UUID, unless this is a tutorial
      if state.forced_events == nil do
        GenServer.cast(messages_state, {:add_message, [%{text: "Log ID:"}, %{bold: true, text: state.ref}]})
      end
      state = broadcast_state_change(state, false)
      {:reply, :ok, state}
    else
      {:reply, :ok, state}
    end
  end

  def handle_call(:get_room_players, _from, state) do
    reserved_seats = state.reserved_seats
    |> Enum.filter(fn {seat, _session_id} -> seat != nil and Map.get(state, seat) != nil and not is_pid(Map.get(state, seat)) end)
    |> Map.new(fn {seat, session_id} -> {seat, %RoomPlayer{
      nickname: if state.players[seat].nickname == "" do
          "player" <> String.slice(Map.get(state, seat) |> Enum.at(-1), 10, 4)
        else state.players[seat].nickname end,
      id: Map.get(state, seat) |> Enum.at(-1),
      session_id: session_id,
      seat: seat
    }} end)
    {:reply, reserved_seats, state}
  end

  def handle_call({:is_playable, seat, tile}, _from, state), do: {:reply, is_playable?(state, seat, tile), state}

  # the AI calls these to figure out if it's allowed to play
  # (this is since they operate on a delay, so state may have changed between when they were
  # notified and when they decide to act)
  def handle_call({:can_discard, seat}, _from, state) do
    {:reply, Actions.can_discard(state, seat), state}
  end

  # marking calls
  def handle_call({:needs_marking?, seat}, _from, state), do: {:reply, Marking.needs_marking?(state, seat), state}
  def handle_call({:is_marked?, marking_player, seat, index, source}, _from, state), do: {:reply, Marking.is_marked?(state, marking_player, seat, index, source), state}
  def handle_call({:can_mark?, marking_player, seat, index, source}, _from, state), do: {:reply, Marking.can_mark?(state, marking_player, seat, index, source), state}

  # log control
  def handle_call({:put_log_loading_mode, mode}, _from, state) do
    prev_mode = state.log_loading_mode
    state = Map.put(state, :log_loading_mode, mode)
    {:reply, prev_mode, state}
  end
  def handle_call({:put_log_seeking_mode, mode}, _from, state) do
    prev_mode = state.log_seeking_mode
    state = Map.put(state, :log_seeking_mode, mode)
    {:reply, prev_mode, state}
  end

  # log walkers and tests use this to figure out if something's wrong
  def handle_call({:awaiting_discard?, seat}, _from, state) do
    {:reply, Actions.can_discard(state, seat), state}
  end

  # debugging only
  def handle_call(:get_log, _from, state) do
    log = Log.output(state)
    {:reply, log, state}
  end
  # debugging only
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end
  def handle_call({:put_state, new_state}, _from, state) do
    state = broadcast_state_change(merge_state(state, new_state), true)
    {:reply, state, state}
  end

  def handle_call(:get_turn, _from, state) do
    {:reply, state.turn, state}
  end
  def handle_call(:get_rules_ref, _from, state) do
    {:reply, state.rules_ref, state}
  end

  # called by exit monitor
  def handle_call({:delete_player, session_id}, _from, state) do
    seat = Map.take(state, [:east, :south, :west, :north])
    |> Enum.filter(fn {_seat, value} -> is_list(value) end)
    |> Enum.find(fn {_seat, session_ids} -> session_id in session_ids end)
    |> case do
      nil -> nil
      {seat, _session_ids} -> seat
    end
    state = if seat in [:east, :south, :west, :north] do
      case Map.get(state, seat) do
        nil  ->
          IO.puts("Player #{seat} somehow exists, and exited")
          state
        [_id] ->
          IO.puts("Player #{player_name(state, seat)} exited")
          state = update_player(state, seat, &%{ &1 | nickname: nil })
          state = Map.put(state, seat, nil)
          state = put_in(state.messages_states[seat], nil)
          # tell everyone else
          push_message(state, player_prefix(state, seat) ++ [%{text: "exited"}])
          state
        [_id | ids]  ->
          state = Map.put(state, seat, ids)
          state
      end
    else state end

    state = if Enum.all?(state.messages_states, fn {_seat, messages_state} -> messages_state == nil end) do
      # all players and spectators have left, schedule a shutdown
      if map_size(state.reserved_seats) <= 1 do
        # immediately stop solo games
        IO.puts("Stopping game #{state.room_code} #{inspect(self())}")
        GenServer.cast(self(), :terminate_game)
      else
        IO.puts("Stopping game #{state.room_code} #{inspect(self())} in 60 seconds")
        :timer.apply_after(60000, GenServer, :cast, [self(), :terminate_game_if_empty])
      end
      state
    else
      # schedule replacing empty seats with AI after 5 seconds
      :timer.apply_after(5000, GenServer, :cast, [self(), {:fill_empty_seats_with_ai, true}])
      state = broadcast_state_change(state)
      state
    end
    {:reply, :ok, state}
  end

  # used by lobby to get a room state from this game
  def handle_call(:get_lobby_room, _from, state) do
    lobby_room = %LobbyRoom{
      players: Map.new(state.players, fn {seat, player} -> {seat,
          if is_list(Map.get(state, seat)) do
            %RoomPlayer{ nickname: player.nickname, seat: seat }
          else nil end
        } end),
      mods: state.mods,
      private: state.private,
      started: true
    }
    {:reply, lobby_room, state}
  end

  def handle_call({:force_event, events, blocking?}, _from, state) do
    state = Map.put(state, :forced_events, events)
    state = Map.put(state, :block_events, blocking?)
    notify_ai(state)
    {:reply, :ok, state}
  end
  def handle_call(:get_forced_events, _from, state), do: {:reply, state.forced_events, state}

  def handle_call({:play_tile, seat, tile_or_index, tsumogiri?}, _from, state) do
    {result, state} = do_play_tile(state, seat, tile_or_index, tsumogiri?)
    {:reply, result == :ok, state}
  end
  def handle_call({:press_button, seat, button_name}, _from, state) do
    {result, state} = do_press_button(state, seat, button_name)
    {:reply, result == :ok, state}
  end
  def handle_call({:figure_out_mark_ix, :hand, seat, tile}, _from, state) do
    {_tile, ix} = figure_out_hand_tile_ix(state.players[seat].hand, state.players[seat].draw, tile, true)
    {:reply, ix, state}
  end
  def handle_call({:figure_out_mark_ix, :calls, seat, [call_name, call_tiles]}, _from, state) do # ["pon", ["1p", "0j", "1p"]]
    normalize = fn call -> call |> Enum.map(&Utils.to_tile/1) |> Utils.strip_attrs() |> Utils.sort_tiles() end
    call_tiles = normalize.(call_tiles)
    calls = state.players[seat].calls
    ix = Enum.find_index(calls, fn {name, tiles} -> name == call_name && normalize.(tiles) == call_tiles end)
    {:reply, ix, state}
  end
  def handle_call({:figure_out_mark_ix, :discard, seat, tile}, _from, state) do
    discards = state.players[seat].discards
    ix = Enum.find_index(discards, fn t -> t == tile or Utils.strip_attrs(t) == tile end)
    {:reply, ix, state}
  end
  def handle_call({:figure_out_mark_ix, source, _seat, _obj}, _from, state) do
    Logger.error("mark for source #{source} without ix param is unimplemented")
    {:reply, nil, state}
  end

  def handle_cast({:initialize_game, log}, state) do
    # run before_start actions
    state = Actions.trigger_event(state, "before_start", %{seat: state.turn})

    state = initialize_new_round(state, log)
    {:noreply, state}
  end

  def handle_cast(:initialize_test, state) do
    # run before_start actions
    state = Actions.trigger_event(state, "before_start", %{seat: state.turn})

    # set starting kyoku and honba now (after before_start, which could clear honba via renchan mod)
    # this is required because tests shouldn't run init_actions, which would set this otherwise
    state = Map.put(state, :kyoku, Rules.get(state.rules_ref, "starting_round", 0))
    state = Map.put(state, :honba, Rules.get(state.rules_ref, "starting_honba", 0))

    state = initialize_new_round(state)
    {:noreply, state}
  end

  def handle_cast(:terminate_game, state) do
    kill_all_tasks(state)
    GenServer.stop(state.supervisor, :normal)
    {:noreply, state}
  end

  def handle_cast(:terminate_game_if_empty, state) do
    if Enum.all?(state.messages_states, fn {_seat, messages_state} -> messages_state == nil end) do
      # all players and spectators have left, shutdown
      IO.puts("Stopping game #{state.room_code} #{inspect(self())}")
      # DynamicSupervisor.terminate_child(RiichiAdvanced.GameSessionSupervisor, state.supervisor)
      kill_all_tasks(state)
      GenServer.stop(state.supervisor, :normal)
    else
      IO.puts("Not stopping game #{state.room_code} #{inspect(self())}")
    end
    {:noreply, state}
  end

  def handle_cast({:fill_empty_seats_with_ai, disconnected?}, state) do
    tsumogiri_bot = Rules.get(state.rules_ref, "tsumogiri_bots", Debug.debug_tsumogiri_bots())
    state = if not state.log_seeking_mode or state.forced_events != nil do
      state = for dir <- state.available_seats, Map.get(state, dir) == nil, disconnected? or not Map.has_key?(state.reserved_seats, dir), reduce: state do
        state ->
          {:ok, ai_pid} = DynamicSupervisor.start_child(state.ai_supervisor, %{
            id: RiichiAdvanced.AIPlayer,
            start: {RiichiAdvanced.AIPlayer, :start_link, [%{game_state: self(), ruleset: state.ruleset, seat: dir, player: state.players[dir], rules_ref: state.rules_ref, shanten_definitions: Rules.get(state.rules_ref, :shanten_definitions), tsumogiri_bot: tsumogiri_bot}]},
            restart: :permanent
          })

          # print unless we're running tutorial tests
          if not (state.log_seeking_mode and state.forced_events != nil) do
            IO.puts("Starting AI for #{dir}: #{inspect(ai_pid)}")
          end

          state = Map.put(state, dir, ai_pid)

          # mark the ai as having clicked the timer, if one exists
          # also give them a nickname that hasn't been used
          nicknames = Constants.ai_names() -- Enum.map(state.players, fn {_seat, player} -> player.nickname end)
          state = update_player(state, dir, &%{ &1 | nickname: Enum.random(nicknames), ready: true })
          
          state
      end
      notify_ai(state)
      state = broadcast_state_change(state)
      state
    else state end
    {:noreply, state}
  end

  def handle_cast({:init_player, session_id, seat}, state) do
    {seat, spectator} = cond do
      seat == "spectator" -> {:east, true}
      # if our session already reserved a seat, force that seat
      :east in state.available_seats  and Map.get(state, :east)  != nil and Map.get(state.reserved_seats, :east, nil) == session_id -> {:east, false}
      :south in state.available_seats and Map.get(state, :south) != nil and Map.get(state.reserved_seats, :south, nil) == session_id -> {:south, false}
      :west in state.available_seats  and Map.get(state, :west)  != nil and Map.get(state.reserved_seats, :west, nil) == session_id -> {:west, false}
      :north in state.available_seats and Map.get(state, :north) != nil and Map.get(state.reserved_seats, :north, nil) == session_id -> {:north, false}
      # otherwise, fill seat based on seat param
      :east in state.available_seats  and seat == "east"  and (Map.get(state, :east)  == nil or is_pid(Map.get(state, :east)))  and Map.get(state.reserved_seats, :east,  nil) in [nil, session_id] -> {:east, false}
      :south in state.available_seats and seat == "south" and (Map.get(state, :south) == nil or is_pid(Map.get(state, :south))) and Map.get(state.reserved_seats, :south, nil) in [nil, session_id] -> {:south, false}
      :west in state.available_seats  and seat == "west"  and (Map.get(state, :west)  == nil or is_pid(Map.get(state, :west)))  and Map.get(state.reserved_seats, :west,  nil) in [nil, session_id] -> {:west, false}
      :north in state.available_seats and seat == "north" and (Map.get(state, :north) == nil or is_pid(Map.get(state, :north))) and Map.get(state.reserved_seats, :north, nil) in [nil, session_id] -> {:north, false}
      # otherwise, fill next available seat
      :east in state.available_seats  and (Map.get(state, :east) == nil  or is_pid(Map.get(state, :east)))  and Map.get(state.reserved_seats, :east,  nil) in [nil, session_id] -> {:east, false}
      :south in state.available_seats and (Map.get(state, :south) == nil or is_pid(Map.get(state, :south))) and Map.get(state.reserved_seats, :south, nil) in [nil, session_id] -> {:south, false}
      :west in state.available_seats  and (Map.get(state, :west) == nil  or is_pid(Map.get(state, :west)))  and Map.get(state.reserved_seats, :west,  nil) in [nil, session_id] -> {:west, false}
      :north in state.available_seats and (Map.get(state, :north) == nil or is_pid(Map.get(state, :north))) and Map.get(state.reserved_seats, :north, nil) in [nil, session_id] -> {:north, false}
      true                                          -> {:east, true}
    end
    state = if spectator do state else disconnect_ai(state, seat) end
    state = if not spectator and Map.get(state.reserved_seats, seat, nil) == nil do
      put_in(state.reserved_seats[seat], session_id)
    else state end
    # this tells the liveview client associated with session_id to call :link_player_socket with socket info
    RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> ":" <> state.room_code, "initialize_player", %{
      "session_id" => session_id,
      "game_state" => self(),
      "state" => state,
      "seat" => seat,
      "spectator" => spectator
    })
    {:noreply, state}
  end
  
  def handle_cast({:fetch_messages, session_id}, state) do
    RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> ":" <> state.room_code, "fetch_messages", %{"session_id" => session_id})
    {:noreply, state}
  end
  
  # log control
  def handle_cast({:load_log_control_state, log_control_state}, state) do
    # send log_control_state with the liveview client associated with session_id
    RiichiAdvancedWeb.Endpoint.broadcast(state.ruleset <> ":" <> state.room_code, "load_log_control_state", %{
      "session_id" => state.reserved_seats.east,
      "game_state" => self(),
      "log_control_state" => log_control_state
    })
    {:noreply, state}
  end

  def handle_cast(:sort_hands, state) do
    state = if not state.log_loading_mode do
      for seat <- state.available_seats, reduce: state do
        state -> Actions.sort_hand(state, seat)
      end
    else state end
    {:noreply, state}
  end

  def handle_cast({:reset_play_tile_debounce, seat}, state) do
    state = Map.update!(state, :play_tile_debounce, &Map.put(&1, seat, false))
    {:noreply, state}
  end
  
  def handle_cast({:reset_big_text, seat}, state) do
    state = update_player(state, seat, &Map.put(&1, :big_text, ""))
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast(:disable_tutorial, state) do
    Rules.disable_tutorial(state.rules_ref)
    state = state
    |> Map.put(:forced_events, nil)
    |> Map.put(:block_events, false)
    |> Map.put(:game_active, true)
    |> Map.put(:kyoku, 0)
    |> Map.put(:honba, 0)
    |> broadcast_state_change()
    {:noreply, state}
  end

  def handle_cast(:pause, state) do
    state = Map.put(state, :game_active, false)
    {:noreply, state}
  end
  def handle_cast(:unpause, state) do
    state = Map.put(state, :game_active, true)
    state = Buttons.recalculate_buttons(state)
    notify_ai(state)
    {:noreply, state}
  end
  def handle_cast({:unpause, seat}, state) do
    seat = if seat == nil do state.turn else seat end
    actions = state.players[seat].deferred_context_actions
    if Debug.debug_actions() do
      IO.puts("Unpausing with #{length(actions)} deferred_context_actions")
    end
    state = Map.put(state, :game_active, true)
    state = Actions.run_deferred_actions(state, seat)
    state = Kyoku.check_after_win(state)
    state = Buttons.recalculate_buttons(state)
    state = broadcast_state_change(state)
    notify_ai(state)
    {:noreply, state}
  end

  def handle_cast({:reindex_hand, seat, from, to}, state) do
    state = Actions.temp_disable_play_tile(state, seat)
    # IO.puts("#{seat} moved tile from #{from} to #{to}")
    state = update_player(state, seat, &%{ &1 | hand: _reindex_hand(&1.hand, from, to) })
    state = broadcast_state_change(state, true)
    {:noreply, state}
  end

  def handle_cast({:run_actions, actions, context}, state) do 
    state = Actions.run_actions(state, actions, context)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:run_deferred_actions, context}, state) do 
    # update first deferred action with context
    state = update_in(state.players[context.seat].deferred_context_actions, fn
      [] -> []
      [{cxt, actions} | context_actions] -> [{Map.merge(cxt, context), actions} | context_actions]
    end)
    state = Actions.run_deferred_actions(state, context.seat)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast(:recalculate_buttons, state) do 
    state = Buttons.recalculate_buttons(state)
    notify_ai(state)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:play_tile, seat, index}, state) do
    {_result, state} = do_play_tile(state, seat, index)
    {:noreply, state}
  end

  def handle_cast({:unset_last_discard, seat}, state) do 
    state = update_player(state, seat, &%{ &1 | last_discard: nil })
    {:noreply, state}
  end

  def handle_cast({:press_button, seat, button_name}, state) do
    {_result, state} = do_press_button(state, seat, button_name)
    {:noreply, state}
  end

  def handle_cast({:press_call_button, seat, call_choice, called_tile}, state) do
    event = ["press_call_button", Atom.to_string(seat), Enum.map(call_choice, &Utils.tile_to_string/1), Utils.tile_to_string(called_tile)]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      Buttons.press_call_button(state, seat, call_choice, called_tile)
      |> finalize.()
    end)
    {:noreply, state}
  end
  
  def handle_cast({:press_first_call_button, seat, button_name}, state) do
    button_choice = Map.get(state.players[seat].button_choices, button_name, nil)
    case button_choice do
      {:call, call_choices} ->
        {called_tile, choices} = Enum.at(call_choices, 0)
        call_choice = Enum.at(choices, 0)
        GenServer.cast(self(), {:press_call_button, seat, call_choice, called_tile})
      _ -> :ok
    end
    {:noreply, state}
  end
  
  def handle_cast({:press_saki_card, seat, choice}, state) do
    {:noreply, Buttons.press_call_button(state, seat, nil, nil, choice)}
  end

  def handle_cast({:trigger_auto_button, seat, auto_button_name}, state) do
    auto_buttons = Rules.get(state.rules_ref, "auto_buttons", %{})
    if Map.has_key?(auto_buttons, auto_button_name) do
      state = Actions.run_actions(state, auto_buttons[auto_button_name]["actions"], %{seat: seat, auto: true})
      state = broadcast_state_change(state)
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_cast({:toggle_auto_button, seat, auto_button_name, enabled}, state) do
    # Keyword.put screws up ordering, so we need to use Enum.map
    state = update_player(state, seat, fn player -> %{ player | auto_buttons: Enum.map(player.auto_buttons, fn {name, desc, on, default} ->
      if auto_button_name == name do {name, desc, enabled, default} else {name, desc, on, default} end
    end) } end)
    state = broadcast_state_change(state)
    
    # schedule a :trigger_auto_button message
    state = if enabled do
      Buttons.trigger_auto_button(state, seat, auto_button_name)
    else state end
    {:noreply, state}
  end

  def handle_cast({:cancel_call_buttons, seat}, state) do
    event = ["press_call_button", Atom.to_string(seat), "cancel"]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      # go back to button clicking phase
      state = update_player(state, seat, fn player -> %{ player | buttons: Buttons.to_buttons(state, seat, player.button_choices), call_buttons: %{}, deferred_context_actions: [], choice: nil } end)
      notify_ai(state)
      state |> finalize.()
    end)
    {:noreply, state}
  end

  def handle_cast(:notify_ai, state) do
    if not state.log_loading_mode do
      if state.game_active do
        GenServer.cast(self(), {:notify_ai, state.available_seats})
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), :notify_ai])
      end
    end
    {:noreply, state}
  end

  def handle_cast({:notify_ai, seats}, state) do
    if not state.log_loading_mode do
      if state.game_active do
        for seat <- seats, is_pid(Map.get(state, seat)) do
          # tell ai to press a button of their choice
          has_buttons = not Enum.empty?(state.players[seat].buttons) and state.players[seat].choice == nil
          has_call_buttons = not Enum.empty?(state.players[seat].call_buttons)
          has_marking_ui = not Enum.empty?(state.marking[seat])
          last_discard_action = get_last_discard_action(state)
          last_discard = if last_discard_action != nil do Map.get(last_discard_action, :tile, nil) else nil end
          last_discarder_status = if last_discard_action != nil do state.players[last_discard_action.seat].status else nil end
          last_call_action = get_last_call_action(state)
          last_called_tile = if last_call_action != nil do Map.get(last_call_action, :called_tile, nil) else nil end
          cond do
            has_marking_ui -> notify_ai_marking(state, seat)
            has_call_buttons -> notify_ai_call_buttons(state, seat)
            has_buttons ->
              # IO.puts("Notifying #{seat} AI about their buttons: #{inspect(state.players[seat].buttons)}")
              params = %{
                seat: seat,
                player: state.players[seat],
                turn: state.turn,
                last_discard: last_discard,
                last_discarder_status: last_discarder_status,
                last_called_tile: last_called_tile,
                closest_american_hands: state.players[seat].cache.closest_american_hands,
              }
              send(Map.get(state, seat), {:buttons, params})
            Actions.can_discard(state, seat) and not Enum.empty?(state.players[seat].cache.playable_indices) ->
              # IO.puts("Notifying #{seat} AI that it's their turn")
              closest_american_hands = state.players[seat].cache.closest_american_hands
              # need to make sure the latest hand calculation is complete
              if not Enum.empty?(closest_american_hands) or state.calculate_closest_american_hands_pid == nil do
                params = %{
                  seat: seat,
                  player: state.players[seat],
                  open_riichis: get_open_riichi_hands(state),
                  visible_tiles: get_visible_tiles(state, seat),
                  closest_american_hands: closest_american_hands
                }
                send(Map.get(state, seat), {:your_turn, params})
              else
                :timer.apply_after(100, GenServer, :cast, [self(), {:notify_ai, seats}])
              end
            true -> nil
          end
        end
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), {:notify_ai, seats}])
      end
    end
    {:noreply, state}
  end

  def handle_cast(:notify_ai_new_round, state) do
    if not state.log_loading_mode do
      if state.game_active do
        Enum.each(state.available_seats, fn seat ->
          if is_pid(Map.get(state, seat)) do
            send(Map.get(state, seat), :initialize)
          end
        end)
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), :notify_ai_new_round])
      end
    end
    {:noreply, state}
  end

  def handle_cast({:notify_ai_marking, seat}, state) do
    if not state.log_loading_mode do
      if state.game_active do
        if is_pid(Map.get(state, seat)) and Marking.needs_marking?(state, seat) do
          # IO.puts("Notifying #{seat} AI about marking")
          state = update_player(state, seat, fn player -> %{ player | ai_thinking: true } end)
          state = broadcast_state_change(state)
          params = %{
            seat: seat,
            player: state.players[seat],
            players: state.players,
            visible_tiles: get_visible_tiles(state, seat),
            revealed_tiles: get_revealed_tiles(state),
            scryed_tiles: get_scryed_tiles(state, seat),
            doras: get_doras(state),
            marked_objects: state.marking[seat],
            closest_american_hands: state.players[seat].cache.closest_american_hands,
          }
          send(Map.get(state, seat), {:mark_tiles, params})
        end
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), {:notify_ai_marking, seat}])
      end
    end
    {:noreply, state}
  end

  def handle_cast({:notify_ai_call_buttons, seat}, state) do
    if not state.log_loading_mode do
      if state.game_active do
        call_choices = state.players[seat].call_buttons
        if is_pid(Map.get(state, seat)) and not Enum.empty?(call_choices) and not Enum.empty?(call_choices |> Map.values() |> Enum.concat()) do
          if Debug.debug_ai() do
            IO.puts("Notifying #{seat} AI about their call buttons: #{inspect(state.players[seat].call_buttons)}")
          end
          state = update_player(state, seat, fn player -> %{ player | ai_thinking: true } end)
          state = broadcast_state_change(state)
          send(Map.get(state, seat), {:call_buttons, %{player: state.players[seat]}})
        end
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), {:notify_ai_call_buttons, seat}])
      end
    end
    {:noreply, state}
  end

  def handle_cast({:notify_ai_declare_yaku, seat}, state) do
    if not state.log_loading_mode do
      if state.game_active do
        if is_pid(Map.get(state, seat)) do
          state = update_player(state, seat, fn player -> %{ player | ai_thinking: true } end)
          state = broadcast_state_change(state)
          send(Map.get(state, seat), {:declare_yaku, %{player: state.players[seat]}})
        end
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), {:notify_ai_declare_yaku, seat}])
      end
    end
    {:noreply, state}
  end

  # this is called by current turn ai when they decide to skip buttons
  def handle_cast({:ai_ignore_buttons, seat}, state) do
    if not state.log_loading_mode do
      if state.game_active do
        if is_pid(Map.get(state, seat)) and seat == state.turn do
          # IO.puts("Notifying #{seat} AI that it's their turn")
          state = update_player(state, seat, fn player -> %{ player | ai_thinking: true } end)
          state = broadcast_state_change(state)
          params = %{
            seat: seat,
            player: state.players[seat],
            open_riichis: get_open_riichi_hands(state),
            visible_tiles: get_visible_tiles(state, seat),
            closest_american_hands: state.players[seat].cache.closest_american_hands,
          }
          send(Map.get(state, seat), {:your_turn, params})
        end
      else
        :timer.apply_after(1000, GenServer, :cast, [self(), {:ai_ignore_buttons, seat}])
      end
    end
    {:noreply, state}
  end

  # this is called by AI when they start thinking of what tile to drop or mark
  def handle_cast({:ai_thinking, seat}, state) do
    state = update_player(state, seat, fn player -> %{ player | ai_thinking: true } end)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:ready_for_next_round, seat}, state) do
    state = update_player(state, seat, &%{ &1 | ready: true })
    {:noreply, state}
  end

  def handle_cast({:toggle_next_dealer, seat, renchan}, state) do
    dealer = Riichi.get_east_player_seat(state.kyoku, state.available_seats)
    if seat == dealer and "renchan_choice" in state.players[dealer].status do
      state = if renchan do
        update_player(state, seat, fn player -> %{ player | status: MapSet.difference(player.status, MapSet.new(["renchan"])) } end)
      else
        update_player(state, seat, fn player -> %{ player | status: MapSet.union(player.status, MapSet.new(["renchan"])) } end)
      end
      state = broadcast_state_change(state)
      {:noreply, state}
    else {:noreply, state} end
  end

  def handle_cast(:dismiss_error, state) do
    state = Map.put(state, :error, nil)
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast(:tick_timer, state) do
    state = cond do
      state.log_loading_mode -> Kyoku.timer_finished(state)
      state.timer == :cancelled -> Map.put(state, :timer, 0)
      state.timer <= 0 or Enum.all?(state.players, fn {_seat, player} -> player.ready end) ->
        state = Map.put(state, :timer, 0)
        state = Kyoku.timer_finished(state)
        state
      true ->
        # IO.inspect(Map.new(state.players, fn {seat, player} -> {seat, player.ready} end))
        Debounce.apply(state.timer_debouncer)
        state = Map.put(state, :timer, state.timer - 1)
        state
    end
    # TODO shouldn't have to broadcast whole state just for timer ticks
    state = broadcast_state_change(state)
    {:noreply, state}
  end

  def handle_cast({:push_message, message}, state) do
    push_message(state, message)
    {:noreply, state}
  end

  def handle_cast({:show_error, message}, state) do
    state = show_error(state, message)
    {:noreply, state}
  end

  def handle_cast({:get_visible_waits, from, seat, index}, state) do
    if Rules.has_key?(state.rules_ref, "show_waits") do
      if state.get_visible_waits_pid do
        Process.exit(state.get_visible_waits_pid, :kill)
      end
      {:ok, pid} = Task.start(fn ->
        hand = state.players[seat].hand ++ state.players[seat].draw
        tile = if index != nil do Enum.at(hand, index) else nil end
        waits = cond do
          index == nil -> get_visible_waits(state, seat, nil)
          is_playable?(state, seat, tile) -> get_visible_waits(state, seat, index)
          true -> %{}
        end
        # since this is called so often we don't want to broadcast_state_change
        # so as an optimization we use send() to send it to the caller
        # we will send %{tile => waits} but caller translates and saves %{index => waits}
        send(from, {:set_visible_waits, seat, hand, tile, waits})
        # then calculate labels for it
        waits = get_visible_wait_labels(state, seat, index, waits)
        send(from, {:set_visible_waits, seat, hand, tile, waits})
      end)
      state = state
      |> Map.put(:get_visible_waits_pid, pid)
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_cast({:mark_tile, marking_player, seat, index, source}, state) do
    event = ["mark", Atom.to_string(marking_player), Atom.to_string(seat), index, Atom.to_string(source)]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      if Marking.needs_marking?(state, marking_player) do
        state = Marking.mark_tile(state, marking_player, seat, index, source)
        state = Marking.adjudicate_marking(state)
        if Marking.needs_marking?(state, marking_player) do
          notify_ai_marking(state, marking_player)
        end
        state |> finalize.()
      else state end
    end)
    {:noreply, state}
  end

  def handle_cast({:unmark_tile, marking_player, seat, index, source}, state) do
    event = ["unmark", Atom.to_string(marking_player), Atom.to_string(seat), Atom.to_string(source), index]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      state = Marking.unmark_tile(state, marking_player, seat, index, source)
      notify_ai_marking(state, marking_player)
      state |> finalize.()
    end)
    {:noreply, state}
  end

  def handle_cast({:confirm_marked_objects, marking_player}, state) do
    event = ["confirm_mark", Atom.to_string(marking_player)]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      Marking.confirm_marked_objects(state, marking_player)
      |> Marking.adjudicate_marking()
      |> finalize.()
    end)
    {:noreply, state}
  end

  def handle_cast({:clear_marked_objects, marking_player}, state) do
    event = ["clear_mark", Atom.to_string(marking_player)]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      state = Marking.clear_marked_objects(state, marking_player)
      notify_ai_marking(state, marking_player)
      state |> finalize.()
    end)
    {:noreply, state}
  end

  def handle_cast({:reset_marking, seat}, state) do
    event = ["cancel_mark", Atom.to_string(seat)]
    {_result, state} = check_forced_events(state, event, fn state, finalize ->
      # run cancel actions
      state = case Marking.get_mark_infos(state.marking[seat], :cancel_actions) do
        [{:cancel_actions, cancel_actions}] -> 
          if Debug.debug_actions() do
            IO.puts("Running cancel actions for #{seat}: #{inspect(cancel_actions)}")
          end
          Actions.run_actions(state, cancel_actions, %{seat: seat})
        _ -> state
      end

      state = Marking.reset_marking(state, seat)

      # go back to button clicking phase
      state = Buttons.recalculate_buttons(state)
      state = update_player(state, seat, fn player -> %{ player | deferred_context_actions: [] } end)
      notify_ai(state)
      state |> finalize.()
    end)
    {:noreply, state}
  end

  def handle_cast({:declare_yaku, seat, yakus}, state) do
    state = update_player(state, seat, &%{ &1 | declared_yaku: yakus })
    button_name = state.players[seat].choice.name
    buttons = Rules.get(state.rules_ref, "buttons", %{})
    if Map.has_key?(buttons, button_name) do
      actions = buttons[button_name]["actions"]
      state = Actions.submit_actions(state, seat, button_name, actions, nil, nil, nil, yakus)
      state = broadcast_state_change(state)
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_cast({:declare_dead_hand, seat, dead_seat}, state) do
    state = American.declare_dead_hand(state, seat, dead_seat)
    {:noreply, state}
  end

  def handle_cast(:calculate_playable_indices, state) do
    {:ok, pid} = async_calculate_playable_indices(state, state.turn, false)
    # set interim playable indices to include every tile
    state = state
    |> update_player(state.turn, &%{ &1 | cache: %{ &1.cache | playable_indices: Enum.with_index(&1.hand ++ &1.draw) |> Enum.map(fn {_, i} -> i end) } })
    |> Map.update!(:calculate_playable_indices_pids, &Map.put(&1, state.turn, pid))
    # IO.puts("done calculating playable indices for #{state.turn}")
    {:noreply, state}
  end

  def handle_cast({:calculate_playable_indices, seat, ignore_buttons?}, state) do
    {:ok, pid} = async_calculate_playable_indices(state, seat, ignore_buttons?)
    # set interim playable indices to include every tile
    state = state
    |> update_player(seat, &%{ &1 | cache: %{ &1.cache | playable_indices: Enum.with_index(&1.hand ++ &1.draw) |> Enum.map(fn {_, i} -> i end) } })
    |> Map.update!(:calculate_playable_indices_pids, &Map.put(&1, seat, pid))
    # IO.puts("done calculating playable indices for #{seat}")
    {:noreply, state}
  end

  def handle_cast({:calculate_closest_american_hands, seats}, state) do
    win_definition = Rules.get(state.rules_ref, "win_definition", [])
    # the am_card_free mod sets win_definition to the empty one, because it uses an alternate wincon
    # in which case we don't calculate closest hands
    if win_definition != [[]] do
      if state.calculate_closest_american_hands_pid do
        Process.exit(state.calculate_closest_american_hands_pid, :kill)
      end
      self = self()
      {:ok, pid} = Task.start(fn ->
        for seat <- seats do
          # player = state.players[seat]
          use_difficulty? = true # "match_start" not in player.status
          closest_american_hands = American.calculate_closest_american_hands(state, seat, 5, use_difficulty?)
          GenServer.cast(self, {:set_closest_american_hands, seat, closest_american_hands})
          # IO.inspect(closest_american_hands |> Enum.map(& &1.pairing_r), label: "#{inspect(player.hand)} #{inspect(player.draw)}\n#{inspect(player.calls)}\ndone calculating closest american hands for seat #{seat}")
        end
      end)
      state = state
      |> Map.put(:calculate_closest_american_hands_pid, pid)
      {:noreply, state}
    else {:noreply, state} end
  end

  def handle_cast({:set_playable_indices, seat, hand_hash, playable_indices}, state) do
    state = state
    |> Map.update!(:calculate_playable_indices_pids, &Map.put(&1, seat, nil))

    player = state.players[seat]
    hand = player.hand ++ player.draw
    if hand_hash == :erlang.phash2(hand) do
      state = update_player(state, seat, &%{ &1 | cache: %{ &1.cache | playable_indices: playable_indices } })
      state = broadcast_state_change(state, false)
      if Marking.needs_marking?(state, seat) do
        notify_ai_marking(state, seat)
      end
      {:noreply, state}
    else
      # async_calculate_playable_indices(state, seat, false)
      {:noreply, state}
    end
  end

  def handle_cast({:set_closest_american_hands, seat, closest_american_hands}, state) do
    state = state
    |> update_player(seat, &%{ &1 | cache: %{ &1.cache | closest_american_hands: closest_american_hands } })
    |> Map.put(:calculate_closest_american_hands_pid, nil)
    # IO.puts("Calculated closest american hands for #{seat}")
    state = broadcast_state_change(state, false)
    {:noreply, state}
  end

  # for minefield ai
  def handle_cast({:get_best_minefield_hand, seat, tenpai_definitions}, state) do
    state = if state.get_best_minefield_hand_pid == nil do
      self = self()
      {:ok, pid} = Task.start(fn ->
        tiles = state.players[seat].hand

        # add a fake :any tile to toimen's discards (resulting state is thrown away once this thread completes)
        toimen = Utils.get_seat(seat, :toimen)
        state = state
        |> update_player(toimen, &%{ &1 | discards: &1.discards ++ [:any] })
        |> Actions.register_discard(toimen, :any, true, true)

        hand_length = Match.get_match_length(tenpai_definitions)
        # look for certain hands
        {_yakuman, _han, _minipoints, hand} = Enum.max([
          # tsuuiisou
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_jihai?/1), 5),
          # chinitsu
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_manzu?/1), 10),
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_pinzu?/1), 10),
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_souzu?/1), 10),
          # honitsu
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_manzu?(&1) or Riichi.is_jihai?(&1)), 10),
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_pinzu?(&1) or Riichi.is_jihai?(&1)), 10),
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_pinzu?(&1) or Riichi.is_jihai?(&1)), 10),
          # tanyao
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_tanyaohai?/1), 10),
          # honroutou
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, Enum.filter(tiles, &Riichi.is_yaochuuhai?/1), 5),
          # any hand
          get_best_minefield_hand(state, seat, tenpai_definitions, hand_length, tiles, 20),
        ])

        # IO.inspect({yakuman, han, minipoints, hand})
        GenServer.cast(self, {:set_best_minefield_hand, seat, tiles, hand})
      end)
      Map.put(state, :get_best_minefield_hand_pid, pid)
    else state end
    {:noreply, state}
  end

  def handle_cast({:set_best_minefield_hand, seat, tiles, hand}, state) do
    len = length(hand)
    if len == 12 or len == 13 do # sanity check
      send(Map.get(state, seat), {:set_best_minefield_hand, tiles, hand})
      notify_ai_marking(state, seat)
    else
      IO.inspect(hand, label: "#{seat} failed to calculate a valid minefield hand")
    end
    state = Map.put(state, :get_best_minefield_hand_pid, nil)
    {:noreply, state}
  end

  def handle_cast({:respawn_on, node_sname}, state) do
    # spawn a game state with an init_action that pulls state from this pid
    sanitized_state = sanitize_state(state)
    init_actions = [["put_state", sanitized_state]]
    args = [room_code: state.room_code, ruleset: state.ruleset, mods: state.mods, config: state.config, private: state.private, reserved_seats: state.reserved_seats, init_actions: init_actions, name: Utils.via_registry("game", state.ruleset, state.room_code)]
    game_spec = Supervisor.child_spec(%{
      id: {RiichiAdvanced.GameSupervisor, state.ruleset, state.room_code},
      start: {RiichiAdvanced.GameSupervisor, :start_link, [args]},
    }, restart: :temporary)
    
    :rpc.cast(node_sname, DynamicSupervisor, :start_child, [RiichiAdvanced.GameSessionSupervisor, game_spec])
    # kill this game instance
    DynamicSupervisor.terminate_child(RiichiAdvanced.GameSessionSupervisor, state.supervisor)
    # this won't immediately make connections shift over,
    # but the idea is to terminate the server after respawning everything
    {:noreply, state}
  end

  # tests make GameState take ownership of a cached rules_ref, ignore this message
  def handle_info({:"ETS-TRANSFER", _rules_ref, _from_pid, _extra}, state) do
    {:noreply, state}
  end

  def sanitize_state(state) do
    Map.drop(state, [
      :ruleset,
      :room_code,
      :mods,
      :supervisor,
      :mutex,
      :smt_solver,
      :ai_supervisor,
      :exit_monitor,
      :play_tile_debounce,
      :play_tile_debouncers,
      :big_text_debouncers,
      :timer_debouncer,
      :east,
      :south,
      :west,
      :north,
      :messages_states,
      :log_loading_mode,
      :log_seeking_mode,
      :rules_ref,
    ])
    |> Map.merge(%{
      game_active: true,
      visible_screen: nil,
      error: nil,
      timer: 0,
    })
  end

  def merge_state(state, new_state) do
    Map.merge(state, sanitize_state(new_state))
  end
end
