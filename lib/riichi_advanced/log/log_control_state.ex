defmodule RiichiAdvanced.LogControlState do
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Debug
  alias RiichiAdvanced.GameState.Log
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.Utils
  use GenServer
  require Logger

  # TODO turn this into a protocol
  # since LogWalker state implements this too
  # also yaku tests mock one of these states
  defmodule LogControl do
    defstruct [
      # params
      ruleset: nil,
      room_code: nil,
      # pids
      game_state_pid: nil,
      log_walker_pid: nil,
      # convenience constants
      rules_ref: nil,
      available_seats: [],
      # state variables
      game_states: %{},
      game_state: nil,
      log: nil,
    ]
  end

  def start_link(init_data) do
    IO.puts("Log supervisor PID is #{inspect(self())}")
    GenServer.start_link(
      __MODULE__,
      %{
        room_code: Keyword.get(init_data, :room_code),
        ruleset: Keyword.get(init_data, :ruleset),
        log_id: Keyword.get(init_data, :log_id),
      },
      name: Keyword.get(init_data, :name))
  end

  def init(state) do
    IO.puts("Log control state PID is #{inspect(self())}")

    # lookup pids of the other processes we'll be using
    [{game_state, _}] = Registry.lookup(:game_registry, Utils.to_registry_name("game_state", state.ruleset, state.room_code))
    [{log_walker, _}] = Registry.lookup(:game_registry, Utils.to_registry_name("log_walker", state.ruleset, state.room_code))

    # read in the log
    log_json = case File.read(Application.app_dir(:riichi_advanced, "/priv/static/logs/#{state.log_id <> ".json"}")) do
      {:ok, log_json} -> log_json
      {:error, _err}  -> nil
    end

    # decode the log json
    log = try do
      case Jason.decode(log_json) do
        {:ok, log} -> log
        {:error, err} ->
          IO.puts("WARNING: Failed to read log file at character position #{err.position}!\nRemember that trailing commas are invalid!")
          %{}
      end
    rescue
      ArgumentError -> 
        IO.puts("WARNING: Log \"#{state.log_id}\" doesn't exist!")
        %{}
    end

    rules_ref = GenServer.call(game_state, :get_rules_ref)
    available_seats = Rules.get(rules_ref, "available_seats", [:east, :south, :west, :north])
    state = Map.merge(state, %LogControl{
      ruleset: state.ruleset,
      room_code: state.room_code,
      game_state_pid: game_state,
      log_walker_pid: log_walker,
      rules_ref: rules_ref,
      available_seats: available_seats,
      log: log,
    })

    if log != %{} do
      GenServer.cast(game_state, {:load_log_control_state, self()})
      GenServer.cast(self(), {:start_walk, 0, 100})
    end

    {:ok, state}
  end

  def print_game_state(state) do
    available_seats = Map.get(state, :available_seats, state.game_state.available_seats)
    south = :south in available_seats
    north = :north in available_seats
    IO.puts("===")
    IO.inspect({"current turn", state.game_state.turn})
    IO.inspect({"game active?", state.game_state.game_active})
    IO.inspect({"awaiting discard?", state.game_state.awaiting_discard})
    IO.inspect({"east's hand", state.game_state.players.east.hand, state.game_state.players.east.draw})
    if south, do: IO.inspect({"south's hand", state.game_state.players.south.hand, state.game_state.players.south.draw})
    IO.inspect({"west's hand", state.game_state.players.west.hand, state.game_state.players.west.draw})
    if north, do: IO.inspect({"north's hand", state.game_state.players.north.hand, state.game_state.players.north.draw})
    IO.inspect({"east's calls", state.game_state.players.east.calls})
    if south, do: IO.inspect({"south's calls", state.game_state.players.south.calls})
    IO.inspect({"west's calls", state.game_state.players.west.calls})
    if north, do: IO.inspect({"north's calls", state.game_state.players.north.calls})
    IO.inspect({"east's pond", state.game_state.players.east.pond})
    if south, do: IO.inspect({"south's pond", state.game_state.players.south.pond})
    IO.inspect({"west's pond", state.game_state.players.west.pond})
    if north, do: IO.inspect({"north's pond", state.game_state.players.north.pond})
    IO.inspect({"east's buttons", state.game_state.players.east.buttons})
    if south, do: IO.inspect({"south's buttons", state.game_state.players.south.buttons})
    IO.inspect({"west's buttons", state.game_state.players.west.buttons})
    if north, do: IO.inspect({"north's buttons", state.game_state.players.north.buttons})
    IO.inspect({"east's call buttons", state.game_state.players.east.call_buttons})
    if south, do: IO.inspect({"south's call buttons", state.game_state.players.south.call_buttons})
    IO.inspect({"west's call buttons", state.game_state.players.west.call_buttons})
    if north, do: IO.inspect({"north's call buttons", state.game_state.players.north.call_buttons})
    IO.inspect({"east's statuses", state.game_state.players.east.status})
    if south, do: IO.inspect({"south's statuses", state.game_state.players.south.status})
    IO.inspect({"west's statuses", state.game_state.players.west.status})
    if north, do: IO.inspect({"north's statuses", state.game_state.players.north.status})
    IO.inspect({"east's counters", state.game_state.players.east.counters})
    if south, do: IO.inspect({"south's counters", state.game_state.players.south.counters})
    IO.inspect({"west's counters", state.game_state.players.west.counters})
    if north, do: IO.inspect({"north's counters", state.game_state.players.north.counters})
    IO.inspect({"marking", state.game_state.marking})
  end

  def skip_buttons(state, except_seats \\ []) do
    for seat <- state.available_seats, seat not in except_seats do
      GenServer.cast(state.game_state_pid, {:press_button, seat, "skip"})
    end
  end

  def send_discard(state, skip_anim, discard_event) do
    prev_mode = GenServer.call(state.game_state_pid, {:put_log_loading_mode, skip_anim}, 30000)
    seat = Log.from_seat(discard_event["player"])
    tile_or_index = Map.get(discard_event, "tile", Map.get(discard_event, "ix", nil))
    tsumogiri? = discard_event["tsumogiri"]
    success? = GenServer.call(state.game_state_pid, {:play_tile, seat, tile_or_index, tsumogiri?}, 30000)
    success? = if not success? do
      # try again
      skip_buttons(state)
      GenServer.call(state.game_state_pid, {:play_tile, seat, tile_or_index, tsumogiri?}, 30000)
    else true end
    state = if success? do
      GenServer.cast(state.game_state_pid, :sort_hands)
      state
    else
      if Debug.debug_log() do
        IO.puts("At event index = #{discard_event["index"]}; couldn't find tile #{inspect(tile_or_index)} in #{seat}'s #{if discard_event["tsumogiri"] do "draw" else "hand" end}!")
        IO.inspect({discard_event})
        state = put_in(state.game_state, GenServer.call(state.game_state_pid, :get_state, 30000))
        print_game_state(state)
      end
      state
    end
    GenServer.call(state.game_state_pid, {:put_log_loading_mode, prev_mode}, 30000)
    state
  end

  def send_button_press(state, skip_anim, button_press_event) do
    prev_mode = GenServer.call(state.game_state_pid, {:put_log_loading_mode, skip_anim}, 30000)
    turn = GenServer.call(state.game_state_pid, :get_turn, 30000)
    button_seats = button_press_event["buttons"]
    |> Enum.with_index()
    |> Enum.filter(fn {button_data, _i} -> button_data["button"] != nil end)
    |> Enum.sort_by(fn {_button_data, i} -> Utils.atamahane_order(turn, Log.from_seat(i)) end)
    {failed_buttons, state} = for {button_data, seat_num} <- button_seats, reduce: {[], state} do
      {failed_buttons, state} ->
        seat = Log.from_seat(seat_num)
        button = button_data["button"]

        success? = GenServer.call(state.game_state_pid, {:press_button, seat, button}, 30000)
        success? = if not success? do
          # try again
          skip_buttons(state)
          GenServer.call(state.game_state_pid, {:press_button, seat, button}, 30000)
        else true end
        {if success? do failed_buttons else [{seat, button} | failed_buttons] end, state}
    end
    state = case failed_buttons do
      [] ->
        # after all buttons have been adjudicated,
        # may have to press call choice button or saki card
        for {button_data, seat_num} <- Enum.with_index(button_press_event["buttons"]) do
          seat = Log.from_seat(seat_num)
          case button_data do
            %{"call_choice" => call_choice} ->
              call_choice = Enum.map(call_choice, &Utils.to_tile/1)
              called_tile = if Map.has_key?(button_data, "called_tile") do
                Utils.to_tile(button_data["called_tile"])
              else nil end
              GenServer.cast(state.game_state_pid, {:press_call_button, seat, call_choice, called_tile})
            %{"choice" => choice} ->
              GenServer.cast(state.game_state_pid, {:press_saki_card, seat, choice})
            _ -> :ok
          end
        end
        GenServer.cast(state.game_state_pid, :sort_hands)
        state
      failed_buttons ->
        if Debug.debug_log() do
          state = put_in(state.game_state, GenServer.call(state.game_state_pid, :get_state, 30000))
          for {seat, button} <- failed_buttons do
            IO.puts("At event index = #{button_press_event["index"]}; couldn't find button #{inspect(button)} in #{seat}'s buttons!")
          end
          IO.inspect({button_press_event})
          print_game_state(state)
        end
        state
    end
    GenServer.call(state.game_state_pid, {:put_log_loading_mode, prev_mode}, 30000)
    state
  end

  def send_mark(state, skip_anim, mark_event) do
    marking_player = Log.from_seat(mark_event["player"])
    source = String.to_existing_atom(mark_event["source"])
    mark_seat = Log.from_seat(mark_event["seat"])
    ix = mark_event["ix"]
    ix = if ix == nil do
      object = case source do
        :hand          -> mark_event["tile"] |> Utils.to_tile()
        :calls         -> mark_event["call"]
        :aside         -> nil
        :discard       -> mark_event["tile"] |> Utils.to_tile()
        :revealed_tile -> nil
        :scry          -> nil
      end
      GenServer.call(state.game_state_pid, {:figure_out_mark_ix, source, mark_seat, object})
    else ix end
    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    prev_mode = GenServer.call(state.game_state_pid, {:put_log_loading_mode, skip_anim}, 30000)

    GenServer.cast(state.game_state_pid, {:mark_tile, marking_player, mark_seat, ix, source})

    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    GenServer.cast(state.game_state_pid, :sort_hands)
    GenServer.call(state.game_state_pid, {:put_log_loading_mode, prev_mode}, 30000)
    state
  end

  def send_unmark(state, skip_anim, mark_event) do
    marking_player = Log.from_seat(mark_event["player"])
    source = String.to_existing_atom(mark_event["source"])
    mark_seat = Log.from_seat(mark_event["seat"])
    ix = mark_event["ix"]
    ix = if ix == nil do
      case source do
        :hand          ->
          tile = mark_event["tile"] |> Utils.to_tile()
          {_tile, ix} = GameState.figure_out_hand_tile_ix(state, mark_seat, tile, true)
          ix
        :calls         ->
          [call_name, call_tiles] = mark_event["call"] # ["pon", ["1p", "0j", "1p"]]
          normalize = fn call -> call |> Enum.map(&Utils.to_tile/1) |> Utils.strip_attrs() |> Utils.sort_tiles() end
          call_tiles = normalize.(call_tiles)
          calls = state.game_state.players[mark_seat].calls
          Enum.find_index(calls, fn {name, tiles} -> name == call_name && normalize.(tiles) == call_tiles end)
        :aside         -> Logger.error("unmark for source #{source} without ix param is unimplemented"); nil
        :discard       ->
          tile = mark_event["tile"] |> Utils.to_tile()
          discards = state.game_state.players[mark_seat].discards
          Enum.find_index(discards, fn t -> t == tile or Utils.strip_attrs(t) == tile end)
        :revealed_tile -> Logger.error("unmark for source #{source} without ix param is unimplemented"); nil
        :scry          -> Logger.error("unmark for source #{source} without ix param is unimplemented"); nil
        _              -> Logger.error("Tried to mark unknown source #{inspect(source)}"); nil
      end
    else ix end
    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    prev_mode = GenServer.call(state.game_state_pid, {:put_log_loading_mode, skip_anim})

    GenServer.cast(state.game_state_pid, {:unmark_tile, marking_player, mark_seat, ix, source})

    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    GenServer.cast(state.game_state_pid, :sort_hands)
    GenServer.call(state.game_state_pid, {:put_log_loading_mode, prev_mode})
    state
  end

  def send_confirm_mark(state, skip_anim, confirm_mark_event) do
    marking_player = Log.from_seat(confirm_mark_event["player"])
    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    prev_mode = GenServer.call(state.game_state_pid, {:put_log_loading_mode, skip_anim})

    GenServer.cast(state.game_state_pid, {:confirm_marked_objects, marking_player})

    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    GenServer.cast(state.game_state_pid, :sort_hands)
    GenServer.call(state.game_state_pid, {:put_log_loading_mode, prev_mode})
    state
  end

  # this is stupid, we should just have a :send_event that checks the passed-in event["type"]

  def handle_call({:send_discard, skip_anim, discard_event}, _from, state) do
    state = send_discard(state, skip_anim, discard_event)
    {:reply, state.game_state, state}
  end

  def handle_call({:send_button_press, skip_anim, button_press_event}, _from, state) do
    state = send_button_press(state, skip_anim, button_press_event)
    {:reply, state.game_state, state}
  end

  def handle_call({:send_mark, skip_anim, mark_event}, _from, state) do
    state = send_mark(state, skip_anim, mark_event)
    {:reply, state.game_state, state}
  end

  def handle_call({:send_unmark, skip_anim, mark_event}, _from, state) do
    state = send_unmark(state, skip_anim, mark_event)
    {:reply, state.game_state, state}
  end

  def handle_call({:send_confirm_mark, skip_anim, mark_event}, _from, state) do
    state = send_confirm_mark(state, skip_anim, mark_event)
    {:reply, state.game_state, state}
  end

  def handle_call(:get_game_state, _from, state) do
    {:reply, state.game_state, state}
  end

  # debug only
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end



  def handle_cast({:put_log, log}, state) do
    state = Map.put(state, :log, log)
    {:noreply, state}
  end

  def handle_cast({:seek, kyoku_index, event_index}, state) do
    saved_state = GenServer.call(state.log_walker_pid, {:get_state, kyoku_index, event_index})
    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, {:put_state, saved_state}))
    state = Map.put(state, :timer, :cancelled)
    {:noreply, state}
  end

  def handle_cast({:start_walk, kyoku_index, gas}, state) do
    state = Map.put(state, :game_state, GenServer.call(state.game_state_pid, :get_state, 300000))
    kyoku_log = state.log["kyokus"] |> Enum.at(kyoku_index, nil)
    if kyoku_log != nil and gas > 0 do
      GenServer.cast(state.log_walker_pid, {:walk_kyoku, kyoku_index, kyoku_log})
      GenServer.cast(self(), {:start_walk, kyoku_index + 1, gas - 1})
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

end
