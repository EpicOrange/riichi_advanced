defmodule RiichiAdvancedWeb.ScoringTestLive do
  alias RiichiAdvanced.AIPlayer
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Actions
  alias RiichiAdvanced.GameState.Buttons
  alias RiichiAdvanced.GameState.American
  alias RiichiAdvanced.GameState.Game
  alias RiichiAdvanced.GameState.Kyoku
  alias RiichiAdvanced.GameState.Player
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.GameState.Scoring
  alias RiichiAdvanced.Match
  alias RiichiAdvanced.ModLoader
  alias RiichiAdvanced.RoomState
  alias RiichiAdvanced.Utils
  use RiichiAdvancedWeb, :live_view
  import RiichiAdvancedWeb.Translations
  require Logger

  def mount(params, session, socket) do
    socket = socket
    |> assign(:session_id, session["session_id"])
    |> assign(:messages, [])
    |> assign(:messages_state, nil)
    |> assign(:nickname, Map.get(params, "nickname", ""))
    |> assign(:lang, Map.get(params, "lang", "en"))
    |> assign(:config, ModLoader.default_config())
    |> assign(:result, "")
    |> assign(:loading, false)
    |> assign(:generating, false)
    |> assign(:generating_processes, 0)
    |> assign(:seat, :east)
    |> assign(:state, %Game{
      ruleset: "riichi",
      room_code: "",
      winners: %{},
      winner_seats: [],
      winner_index: 0,
      timer: -1,
      visible_screen: nil,
      players: Map.new([:east, :south, :west, :north], fn seat -> {seat, %Player{}} end),
      delta_scores: %{},
      delta_scores_reason: nil,
      available_seats: [:east, :south, :west, :north],
      txns: [],
      kyoku: 0,
      next_dealer: nil,
      rules_text: %{},
      rules_text_order: [],
      game_active: true,
      turn: :east,
      actions: [],
      wall: [],
      wall_index: 0,
      interruptible_actions: %{},
      marking: Map.new([:east, :south, :west, :north], fn seat -> {seat, []} end),
      mutex: nil,
      smt_solver: nil,
      log_loading_mode: true,
    })
    |> assign(:room_state, %{
      scoring_test: true,
      ruleset: "riichi",
      mods: %{},
      categories: [],
      room_code: "",
      rules_pid: nil,
    })
    |> assign(:ruleset, nil)
    |> assign(:ruleset_json, nil)
    |> assign(:yaku, [])
    |> assign(:yaku_list_names, [])
    |> assign(:yaku_lists, [])
    |> assign(:extra_yaku_lists, [])
    |> assign(:minipoint_name, "Fu")
    |> assign(:minipoints, 0)
    |> assign(:tiles, [])
    |> assign(:hand, [])
    |> assign(:hand_length, 13) # excludes winning tile
    |> assign(:calls, [])
    |> assign(:call_selection_ixs, [])
    |> assign(:call_buttons, %{})
    |> assign(:selected_call_button, nil)
    |> assign(:rules_ref, nil)
    |> assign(:ruleset_json, "{}")
    |> assign(:hand_str, "")
    |> assign(:generated_hands, [])
    |> assign(:generated_hands_rules_ref, nil)
    # |> assign(:hand, [:"4m", :"2m", :"3m", :"4p", :"4p", :"4p", :"5p", :"6p", :"7p", :"3s", :"4s", :"2s", :"2s", :"2s"])

    if connected?(socket) do
      uuid = Ecto.UUID.generate()
      socket = assign(socket, :uuid, uuid)
      {:ok, _pid} = Mutex.start_link(name: Utils.via_registry("mutex", "scoringtest", uuid))
      {:ok, _pid} = ExSMT.Solver.start_link(name: Utils.via_registry("smt_solver", "scoringtest", uuid), room_code: uuid, ruleset: "scoringtest")
      [{mutex, _}] = Utils.registry_lookup("mutex", "scoringtest", uuid)
      [{smt_solver, _}] = Utils.registry_lookup("smt_solver", "scoringtest", uuid)
      socket = assign(socket, :room_state, %{ socket.assigns.room_state |
        ruleset: "riichi",
        room_code: uuid,
      })
      socket = assign(socket, :state, %{ socket.assigns.state | mutex: mutex, smt_solver: smt_solver })
      messages_init = RiichiAdvanced.MessagesState.link_player_socket(socket.root_pid, socket.assigns.session_id)
      socket = if Map.has_key?(messages_init, :messages_state) do
        socket = assign(socket, :messages_state, messages_init.messages_state)
        # subscribe to message updates
        Phoenix.PubSub.subscribe(RiichiAdvanced.PubSub, "messages:" <> socket.assigns.session_id)
        GenServer.cast(messages_init.messages_state, :poll_messages)
        socket
      else socket end
      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  @excluded_rulesets ["minefield", "saki", "custom"]
  def render(assigns) do
    excluded_rulesets = @excluded_rulesets
    ~H"""
    <div id="container" phx-hook="ClickListener">
      <input id="tile-numbers-checkbox" type="checkbox" class="tile-numbers-checkbox" phx-update="ignore">
      <label for="tile-numbers-checkbox" class="game-bottom-element">123</label>
      <div class="scoringtest-container">
        <input id="show-yaku" name="scoringtest-header" type="radio" phx-update="ignore">
        <input id="show-mods" name="scoringtest-header" type="radio" phx-update="ignore">
        <input id="show-config" name="scoringtest-header" type="radio" phx-update="ignore">
        <input id="show-none" name="scoringtest-header" type="radio" phx-update="ignore" phx-click="save_mods">
        <header>
          <div><%= t(@lang, "Ruleset") %></div>
          <form>
            <select name="ruleset" class="ruleset-dropdown" phx-change="switch_ruleset">
              <%= for {ruleset, name, _desc} <- Constants.available_rulesets(), ruleset not in excluded_rulesets do %>
                <%= if ruleset == @ruleset do %>
                  <option value={ruleset} selected><%= name %></option>
                <% else %>
                  <option value={ruleset}><%= name %></option>
                <% end %>
              <% end %>
            </select>
          </form>
          <label for="show-yaku"><%= t(@lang, "Vars") %></label>
          <label for="show-mods"><%= t(@lang, "Mods") %></label>
          <label for="show-config"><%= t(@lang, "Config") %></label>
          <label for="show-none"><%= t(@lang, "None") %></label>
        </header>
        <div class="hand-outer-container">
          <.live_component module={RiichiAdvancedWeb.HandSelectionComponent}
            id="scoringtest-hand"
            lang={@lang}
            ruleset={@ruleset}
            hand={@hand}
            hand_length={@hand_length}
            calls={@calls}
            call_selection_ixs={@call_selection_ixs}
            call_buttons={@call_buttons}
            selected_call_button={@selected_call_button}
            reindex_hand={&send(self(), {:reindex_hand, &1, &2})}
            tiles={@tiles} />
        </div>
        <div class="yaku-outer-container">
          <.live_component module={RiichiAdvancedWeb.YakuSelectionComponent}
            id="scoringtest-yaku"
            lang={@lang}
            ruleset={@ruleset}
            yaku={@yaku}
            yaku_list_names={@yaku_list_names}
            minipoints={@minipoints}
            minipoint_name={@minipoint_name}
            seat={@seat}
            kyoku={@state.kyoku}
            available_seats={@state.available_seats}
            pot={@state.pot}
            honba={@state.honba} />
        </div>
        <div class="mods-container">
          <.live_component module={RiichiAdvancedWeb.ModSelectionComponent}
            id="scoringtest-mods"
            lang={@lang}
            ruleset={@ruleset}
            mods={@room_state.mods}
            categories={@room_state.categories} />
        </div>
        <div class="config-container">
          <textarea name="config" phx-blur="save_config"><%= @config %></textarea>
        </div>
        <form phx-submit="submit_hand" phx-change="submit_hand" class="scoring-test-bottom-buttons">
          <input type="text" name="hand_str" value={@hand_str}>
          <%= if @generating do %>
            <button><%= t(@lang, "Generating...") %></button>
          <% else %>
            <button name="generate" type="submit" class="shrink"><%= t(@lang, "Generate") %></button>
            <button name="clear" type="submit" class="shrink"><%= t(@lang, "Clear") %></button>
          <% end %>
          <%= if @loading do %>
            <button><%= t(@lang, "Scoring...") %></button>
          <% else %>
            <button name="ron" type="submit"><%= t(@lang, "Ron") %></button>
            <button name="tsumo" type="submit"><%= t(@lang, "Tsumo") %></button>
          <% end %>
        </form>
        <.live_component module={RiichiAdvancedWeb.WinWindowComponent}
          id="win-window"
          game_state={@state}
          seat={@seat}
          lang={@lang}
          winner={Map.get(@state.winners, Enum.at(@state.winner_seats, @state.winner_index), nil)}
          timer={@state.timer}
          visible_screen={@state.visible_screen}
          />
        <.live_component module={RiichiAdvancedWeb.ScoreWindowComponent}
          id="score-window"
          seat={@seat}
          lang={@lang}
          players={@state.players}
          winners={@state.winners}
          delta_scores={@state.delta_scores}
          delta_scores_reason={@state.delta_scores_reason}
          timer={@state.timer}
          visible_screen={@state.visible_screen}
          available_seats={@state.available_seats}
          txns={@state.txns}
          kyoku={@state.kyoku}
          next_dealer={@state.next_dealer}
          rules_ref={@rules_ref}
          />
        <.live_component module={RiichiAdvancedWeb.RulesPopoverComponent} id="rules-popover" rules_text={@state.rules_text} rules_text_order={@state.rules_text_order} lang={@lang} />
      </div>
      <div class="top-right-container">
        <.live_component module={RiichiAdvancedWeb.MenuButtonsComponent} id="menu-buttons" lang={@lang} />
      </div>
      <.live_component module={RiichiAdvancedWeb.MessagesComponent} id="messages" messages={@messages} messages_state={@messages_state} lang={@lang} />
      <div class="ruleset">
        <div class="ruleset-text"><%= t(@lang, "Ruleset:") %></div>
        <textarea readonly><%= @ruleset_json %></textarea>
      </div>
    </div>
    """
  end

  def get_selected_yaku(yaku_assigns) do
    yaku_assigns
    |> Enum.filter(& &1.selected)
    |> Enum.group_by(& &1.list_name)
    |> Enum.flat_map(fn {_list_name, yaku} -> Enum.map(yaku, &{&1.name, [&1.value, &1.value_name]}) end)
  end
  
  def switch_to_ruleset(socket, ruleset) when ruleset != socket.assigns.ruleset do
    # mock room state
    socket = assign(socket, :room_state, %{ socket.assigns.room_state |
      ruleset: ruleset,
      room_code: socket.assigns.uuid,
    } |> RoomState.start_update_rules_task())
    socket = assign(socket, :state, %{ socket.assigns.state | ruleset: ruleset })
    socket
  end
  def switch_to_ruleset(socket, _ruleset), do: socket

  def retrieve_yaku_lists(socket) do
    rules_ref = socket.assigns.rules_ref
    score_rules = Rules.get(rules_ref, "score_calculation", %{})
    point_names = %{
      "yaku_lists" => Map.get(score_rules, "point_name", ""),
      "extra_yaku_lists" => Map.get(score_rules, "point_name", ""),
    }
    prev_selections = socket.assigns.yaku
    |> Enum.filter(& &1.selected == true)
    |> MapSet.new(& &1.name)
    parse_yaku = fn list_name ->
      Rules.get(rules_ref, list_name, [])
      |> Enum.map(fn yaku = %{"display_name" => name, "value" => value} -> %{
        name: name,
        desc: Map.get(yaku, "desc", ""),
        value: if is_list(value) do Enum.at(value, 0) else value end,
        list_name: list_name,
        value_name: Map.get(point_names, list_name, if is_list(value) do Enum.at(value, 1) else "" end),
        selected: MapSet.member?(prev_selections, name),
        index: 0,
      } end)
    end
    yaku_lists = Map.get(score_rules, "yaku_lists", [])
    extra_yaku_lists = Map.get(score_rules, "extra_yaku_lists", [])
    yaku_list_names = yaku_lists ++ extra_yaku_lists

    socket = socket
    |> assign(:yaku_lists, yaku_lists)
    |> assign(:extra_yaku_lists, extra_yaku_lists)
    |> assign(:yaku_list_names, yaku_list_names)
    |> assign(:yaku, 
      Enum.flat_map(yaku_list_names, parse_yaku)
      |> Enum.uniq()
      |> Enum.with_index()
      |> Enum.map(fn {yaku, i} -> %{yaku | index: i} end)
    ) 
    |> assign(:minipoint_name, Map.get(score_rules, "minipoint_name", nil))
    socket
  end

  defp mock_winning_tile(state, seat, win_source, winning_tile) do
    seat2 = Utils.get_seat(seat, :toimen)
    seat2 = if seat2 in state.available_seats do seat2 else Utils.get_next_player_turn(seat, state.available_seats) end
    state = if win_source == :discard do
      state
      |> GameState.update_player(seat2, &%{ &1 | pond: [winning_tile], discards: [winning_tile] })
      |> Actions.register_discard(seat2, winning_tile, true, true)
    else
      state
      |> Actions.register_discard(seat2, :"1m", true, true) # invalidate tenhou
      |> GameState.update_player(seat, &%{ &1 | draw: [winning_tile] })
    end
    state
  end

  def score_hand(state, seat, hand, calls, is_ron?, selected_yaku \\ [], minipoints \\ 0)
  def score_hand(state, _seat, [], [], _is_ron?, _selected_yaku, _minipoints), do: state
  def score_hand(state, seat, hand, calls, is_ron?, selected_yaku, minipoints) do
    wall = Enum.map(Rules.get(state.rules_ref, "wall", []), &Utils.to_tile(&1))
    dead_wall_length = Rules.get(state.rules_ref, "initial_dead_wall_length", 0)
    {wall, dead_wall} = if dead_wall_length > 0 do
      Enum.split(wall, -dead_wall_length)
    else {wall, []} end
    state = %{ state |
      wall: wall,
      dead_wall: dead_wall,
      log_state: %{log: []},
      timer: -1,
      round_result: nil,
      winners: %{},
      winner_seats: [],
      winner_index: 0,
      delta_scores: %{},
      delta_scores_reason: nil,
      next_dealer: nil,
      tags: %{},
      txns: [],
    }
    initial_score = Rules.get(state.rules_ref, "initial_score", 0)
    tile_freqs = Enum.frequencies(state.wall ++ state.dead_wall)
    all_attrs = Rules.get(state.rules_ref, :all_attrs, [])
    state = GameState.update_all_players(state, fn seat, player -> %Player{
      nickname: Atom.to_string(seat) |> String.capitalize(),
      score: initial_score,
      start_score: initial_score,
      tile_behavior: %{ player.tile_behavior | tile_freqs: tile_freqs, attrs: all_attrs }
    } end)
    {winning_tile, hand} = List.pop_at(hand, -1)
    state = GameState.update_player(state, seat, &%{ &1 | hand: hand, calls: calls })
    win_source = if is_ron? do :discard else :draw end
    state = mock_winning_tile(state, seat, win_source, winning_tile)
    # avoid haitei/houtei/early win
    state = put_in(state.wall_index, div(length(state.wall) + length(state.available_seats) * 13, 2))
    scoring_key = case Rules.get(state.rules_ref, "scoring_logic", %{}) do
      %{"ron" => _} -> if is_ron? do "ron" else "tsumo" end
      %{"win" => _} -> "win"
      _ -> nil
    end
    # add manually selected fu
    state = if minipoints > 0 do update_in(state.players[seat].counters, &Map.put(&1, "fu", minipoints)) else state end
    # score using this fu
    state = Kyoku.win(state, seat, win_source, scoring_key)
    state = Map.put(state, :timer, -1)
    # add manually selected yaku
    state = update_in(state.winners[seat].yaku, & &1 ++ selected_yaku)
    # calculate delta_scores
    winner = state.winners[seat]
    state = Actions.trigger_event(state, "after_win", winner)
    {state, delta_scores, delta_scores_reason} = Scoring.adjudicate_win_scoring(state)
    state
    |> Map.put(:delta_scores, delta_scores)
    |> Map.put(:delta_scores_reason, delta_scores_reason)
    |> Map.put(:visible_screen, :winner)
  end

  defp make_hand_flowerless(state, seat) do
    state = put_in(state.turn, seat)
    state = Buttons.recalculate_buttons(state)
    player = state.players[seat]
    # IO.inspect(Utils.sort_tiles(player.hand), label: "hand")
    # IO.inspect(player.buttons, label: "buttons")
    if not Enum.empty?(player.buttons) do
      button = cond do
        "start_flower" in player.buttons -> "start_flower"
        "start_no_flower" in player.buttons -> "start_no_flower"
        "flower" in player.buttons -> "flower"
        "nukidora" in player.buttons -> "nukidora"
        "skip" in player.buttons -> "skip"
        true -> Enum.random(player.buttons)
      end
      state = Buttons.press_button(state, seat, button)
      state = case Map.get(state.players[seat].button_choices, button, nil) do
        {:call, call_choices} ->
          {called_tile, choices} = Enum.at(call_choices, 0)
          call_choice = Enum.at(choices, 0)
          Buttons.press_call_button(state, seat, call_choice, called_tile)
        _ -> state
      end
      # RiichiAdvanced.LogControlState.print_game_state(%{game_state: state})
      if button != "skip" do
        make_hand_flowerless(state, seat)
      else state end
    else state end
  end
  defp obtain_nonflower_tile(state, seat, eligible_tiles) do
    # find a tile that exists in the wall and is not a flower
    wall = Enum.drop(state.wall, state.wall_index)
    Enum.reduce_while(Enum.shuffle(eligible_tiles), {state, nil}, fn tile, {state, _} ->
      case Enum.find_index(wall, &Utils.same_tile(tile, &1, state.players[seat].tile_behavior)) do
        nil -> {:cont, {state, nil}}
        tile_ix ->
          # swap-replace
          state = update_in(state.wall, &List.replace_at(&1, state.wall_index + tile_ix, Enum.at(state.wall, 0)))
          state = update_in(state.wall, &List.replace_at(&1, state.wall_index, tile))
          state = GameState.update_player(state, seat, &%{ &1 | hand: Utils.remove_attr(&1.draw, "_draw") ++ &1.hand, draw: [] })
          state = Actions.draw_tile(state, seat, 1)
          num_calls = length(state.players[seat].calls)
          state = make_hand_flowerless(state, seat)
          if num_calls != length(state.players[seat].calls) do
            state = put_in(state.players[seat].draw, [])
            {:cont, {state, nil}}
          else {:halt, {state, tile}} end
      end
    end)
  end

  def _generate_new_hand_v2(state, hand_length, seat, win_source) do
    # generate a 13-tile hand + a draw
    # then repeatedly:
    # - replace all flowers
    # - delete a tile
    # - calculate waits
    # - if tenpai:
    #   + draw the first wait that gives enough han
    # - otherwise:
    #   + draw a random wait (using draw action do avoid just_discarded)

    shanten_definitions = Rules.get(state.rules_ref, :shanten_definitions, %{})
    defns = [
      Map.get(shanten_definitions, :win),
      Map.get(shanten_definitions, :tenpai),
      Map.get(shanten_definitions, :iishanten),
      Map.get(shanten_definitions, :ryanshanten),
      Map.get(shanten_definitions, :sanshanten),
      Map.get(shanten_definitions, :suushanten),
      Map.get(shanten_definitions, :uushanten),
      Map.get(shanten_definitions, :roushanten),
    ] |> Enum.reject(&is_nil/1)
    min_han = Rules.get(state.rules_ref, "constants", %{}) |> Map.get("min_points", 0)
    state = update_in(state.wall, &Enum.shuffle/1)
    state = put_in(state.players[seat].hand, Enum.take(state.wall, hand_length))
    state = put_in(state.players[seat].draw, [Enum.at(state.wall, hand_length)])
    state = put_in(state.wall_index, hand_length + 1)
    state = make_hand_flowerless(state, seat)
    tile_behavior = state.players[seat].tile_behavior
    ai_state = %{
      initialized: true,
      ruleset: state.ruleset,
      tsumogiri_bot: false,
      player: state.players[seat],
      shanten_definitions: shanten_definitions,
      shanten: -1,
    }

    {state, _ai_state} = Enum.reduce_while(1..hand_length, {state, ai_state}, fn _, {state, ai_state} ->
      hand = state.players[seat].hand
      draw = state.players[seat].draw
      # IO.inspect(Utils.sort_tiles(hand), label: "hand (#{length(hand)}/#{hand_length})")
      # IO.inspect(Utils.sort_tiles(draw), label: "draw (#{length(draw)})")
      # discard a tile
      playables = Enum.with_index(hand ++ draw) # assume every tile is discardable
      ai_state = put_in(ai_state.player, state.players[seat])
      {{_discard, index}, shanten} = cond do
        state.ruleset == "american" ->
          closest_american_hands = American.calculate_closest_american_hands(state, seat, 1)
          case AIPlayer.choose_american_discard(ai_state, playables, closest_american_hands) do
            {nil, _} -> {{nil, nil}, :infinity}
            t -> t
          end
        true ->
          case AIPlayer.choose_discard(ai_state, playables, []) do
            {nil, _} -> {{nil, nil}, :infinity}
            t -> t
          end
      end
      state = cond do
        index == nil -> nil
        index < hand_length -> update_in(state.players[seat].hand, &List.delete_at(&1, index))
        index == hand_length -> update_in(state.players[seat].draw, &List.delete_at(&1, 0))
        true -> nil
      end
      cond do
        state == nil ->
          # Logger.error("Failed to discard from hand #{inspect(state.players[seat].hand)}")
          {:halt, {nil, nil}}
        state.ruleset != "american" and ai_state.shanten != -1 and ai_state.shanten - 1 != shanten ->
          # Logger.error("Could not discard #{index} from hand #{inspect(state.players[seat].hand)}: failed to advance shanten (#{ai_state.shanten}->#{shanten}), aborting")
          {:halt, {nil, nil}}
        true ->
          state = GameState.update_player(state, seat, &%{ &1 | hand: Utils.remove_attr(&1.draw, "_draw") ++ &1.hand, draw: [] })
          ai_state = put_in(ai_state.shanten, shanten)
          # calculate new waits based on shanten
          hand = state.players[seat].hand
          waits = if state.ruleset == "american" do
            case American.calculate_closest_american_hands(state, seat, 1) do
              [] -> [:"1j"]
              [am_hand | _] ->
                waits = am_hand.missing_tiles
                if :"1f" in waits do
                  [:"2f", :"3f", :"4f", :"1g", :"2g", :"3g", :"4g" | waits]
                else waits end
            end
          else
            IO.inspect(state.ruleset, label: "ruleset")
            IO.inspect(shanten, label: "shanten")
            defn = Enum.at(defns, shanten, Enum.at(defns, 0, []))
            Match.get_waits(hand, [], defn, tile_behavior)
          end
          case waits do
            [] ->
              # Logger.error("No waits for hand #{inspect(state.players[seat].hand)}, aborting")
              {:halt, {nil, nil}}
            waits when shanten > 0 -> 
              # add any nonflower wait to our hand
              # IO.inspect(Utils.sort_tiles(waits), label: "waits")
              {state, wait} = obtain_nonflower_tile(state, seat, waits)
              if wait == nil do
                # Logger.error("Failed to find a tile from #{inspect(waits)} to add to hand #{inspect(state.players[seat].hand)}, aborting")
                {:halt, {nil, nil}}
              else {:cont, {state, ai_state}} end
            waits ->
              # IO.inspect(Utils.sort_tiles(hand), label: "final hand")
              # IO.inspect(Utils.sort_tiles(waits), label: "final waits")
              # add the first wait to our hand that scores well
              state = Enum.reduce_while(Enum.shuffle(waits), state, fn winning_tile, state ->
                {state, winning_tile} = obtain_nonflower_tile(state, seat, [winning_tile])
                # IO.inspect(Utils.sort_tiles(waits), label: "winning_tile")
                if winning_tile != nil do
                  scoring_logic = Rules.get(state.rules_ref, "scoring_logic", %{})
                  scoring_key = Enum.find([if win_source == :draw do "tsumo" else "ron" end, "win"], &Map.has_key?(scoring_logic, &1))
                  win_state = state
                  |> mock_winning_tile(seat, win_source, winning_tile)
                  |> Kyoku.win(seat, win_source, scoring_key)
                  winner = win_state.winners[seat]
                  # IO.inspect(Utils.sort_tiles(hand), label: "winning hand")
                  # IO.inspect(winner.points, limit: :infinity)
                  enough? = winner.points >= min_han or winner.points2 > 0
                  if enough? do {:halt, win_state} else {:cont, state} end
                else {:cont, state} end
              end)
              {:halt, if Enum.empty?(state.winner_seats) do
                Logger.error("Failed to find a final wait from #{inspect(waits)} to add to tenpai hand #{inspect(state.players[seat].hand)}, aborting")
                {nil, nil}
              else {state, ai_state} end}
          end
      end
    end)
    state
  end

  @removed_statuses MapSet.new(["initial_flowers", "match_start", "first_charleston", "charleston_right", "charleston_across", "charleston_left"])
  def generate_new_hand_v2(state, hand_length) do
    if Rules.get(state.rules_ref, :shanten_definitions) == nil do
      # IO.puts("can't generate hands due to no shanten definitions")
      %{}
    else
      seat = Enum.random(state.available_seats)
      win_source = Enum.random([:discard, :draw])

      # prepare state
      state = GameState.initialize_new_round(state)
      state = for seat2 <- state.available_seats, reduce: state do
        state -> GameState.update_player(state, seat2, &%{ &1 | hand: [], draw: [], status: MapSet.difference(&1.status, @removed_statuses) })
      end
      state = Actions.change_turn(state, seat)
      state = put_in(state.players[seat].draw, [])

      case _generate_new_hand_v2(state, hand_length, seat, win_source) do
        nil ->
          # IO.puts("failed to generate hand")
          %{}
        state -> 
          state = Map.put(state, :win_source, win_source)
          state = Map.put(state, :timer, -1)
          state = Map.put(state, :visible_screen, nil)
          winning_tile = state.winners[seat].winning_tile
          if winning_tile == nil do
            # Logger.error("Somehow failed to get a winning tile for hand #{inspect(state.players[seat].hand)}, win source is #{inspect(win_source)}, seat is #{inspect(seat)}, winner seats is #{inspect(state.winner_seats)}")
            RiichiAdvanced.LogControlState.print_game_state(%{game_state: state})
            %{}
          else
            # IO.puts("successfully generated hand")
            %{
              state: state,
              rules_ref: state.rules_ref,
              hand: Utils.sort_tiles(state.players[seat].hand) ++ [winning_tile],
              calls: state.players[seat].calls,
              win_source: win_source,
              seat: seat,
            }
          end
      end
    end
  end

  def load_pregenerated_hand(socket) when not socket.assigns.generating, do: socket
  def load_pregenerated_hand(socket) do
    # IO.puts("loading pregenerated hand")
    case socket.assigns.generated_hands do
      [] ->
        # IO.puts("generated_hands is empty")
        socket
      [result | generated_hands] ->
        socket = assign(socket, :generated_hands, generated_hands)
        socket = assign(socket, result)
        socket = assign(socket, :generating, false)
        socket = assign(socket, :visible_screen, nil)
        hand = Utils.strip_attrs(result.hand, :invisible)
        calls = Enum.map(result.calls, fn {name, call} -> {name, Utils.strip_attrs(call, :invisible)} end)
        assign(socket, :hand_str, Utils.serialize_hand(Enum.drop(hand, -1), calls, Enum.take(hand, -1)))
    end
  end
  def load_generated_hand(socket, result) when not is_map_key(result, :hand), do: socket
  def load_generated_hand(socket, result) do
    rules_ref = Map.get(result, :rules_ref)
    socket = assign(socket, :generating_processes, & &1 - 1)
    socket = if rules_ref != socket.assigns.generated_hands_rules_ref do
      socket = assign(socket, :generated_hands, [])
      socket = assign(socket, :generated_hands_rules_ref, rules_ref)
      socket
    else socket end
    socket = assign(socket, :generated_hands, [result | Enum.take(socket.assigns.generated_hands, 9)])
    # IO.puts("Have #{length(socket.assigns.generated_hands)} hands stored")
    socket
  end

  # how many hand tiles should a length n call represent?
  def call_repr_size(1), do: 0
  def call_repr_size(2), do: 2
  def call_repr_size(_), do: 3

  def handle_event("back", _assigns, socket) do
    socket = push_navigate(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&ruleset=#{socket.assigns.ruleset}")
    {:noreply, socket}
  end

  def handle_event("double_clicked", _assigns, socket), do: {:noreply, socket}
  def handle_event("right_clicked", _assigns, socket), do: {:noreply, socket}
  def handle_event("change_language", %{"lang" => lang}, socket), do: {:noreply, assign(socket, :lang, lang)}
  def handle_event("switch_ruleset", %{"ruleset" => ruleset}, socket), do: {:noreply, push_patch(socket, to: ~p"/scoringtest?ruleset=#{ruleset}")}
  def handle_event("save_config", %{"value" => value}, socket), do: {:noreply, socket |> assign(:config, value) |> assign(:room_state, RoomState.start_update_rules_task(socket.assigns.room_state))}

  # reuse RoomState's functions for mod selection stuff
  # ideally these functions would be in mod_selection_component.ex,
  # but that would require passing in a lot of callbacks in order to update shared room state
  # not sure if there is a cleaner way

  def handle_event("toggle_mod", %{"mod" => mod, "enabled" => enabled}, socket) do
    enabled = enabled == "true"
    socket = assign(socket, :room_state, RoomState.toggle_mod(socket.assigns.room_state, mod, not enabled))
    socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
    {:noreply, socket}
  end

  def handle_event("change_mod_config", assigns, socket) do
    %{"mod" => mod, "name" => name} = assigns
    ix = String.to_integer(assigns[name])
    socket = assign(socket, :room_state, RoomState.change_mod_config(socket.assigns.room_state, mod, name, ix))
    socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
    {:noreply, socket}
  end

  def handle_event("toggle_category", %{"category" => category}, socket) do
    socket = assign(socket, :room_state, RoomState.toggle_category(socket.assigns.room_state, category))
    socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
    {:noreply, socket}
  end

  def handle_event("reset_mods_to_default", _assigns, socket) do
    socket = assign(socket, :room_state, RoomState.reset_mods_to_default(socket.assigns.room_state))
    socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
    {:noreply, socket}
  end

  def handle_event("randomize_mods", _assigns, socket) do
    socket = assign(socket, :room_state, RoomState.randomize_mods(socket.assigns.room_state))
    socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
    {:noreply, socket}
  end

  def handle_event("import_mods", %{"mods" => mods_json}, socket) do
    # silent 200kB limit
    socket = if byte_size(mods_json) <= 200 * 1024 do
      case Jason.decode(mods_json) do
        {:ok, mods} ->
          socket = assign(socket, :room_state, RoomState.import_mods(socket.assigns.room_state, mods))
          socket = assign(socket, :room_state, RoomState.start_update_rules_task(socket.assigns.room_state))
          socket
        _ -> socket
      end
    else socket end
    {:noreply, socket}
  end

  def handle_event("export_mods", _assigns, socket) do
    mods = RoomState.get_enabled_mods(socket.assigns.room_state)
    socket = push_event(socket, "export-mods", %{mods: Jason.encode!(mods)})
    {:noreply, socket}
  end

  # for hand selection component
  def handle_event("add_hand_tile", %{"tile" => serialized_tile}, socket) do
    [tile | attrs] = String.split(serialized_tile, "#")
    tile = Utils.construct_tile(tile, attrs)
    hand = Enum.take(socket.assigns.hand ++ [tile], 1 + socket.assigns.hand_length)
    hand_str = if length(hand) > socket.assigns.hand_length do
      Utils.serialize_hand(Enum.drop(hand, -1), socket.assigns.calls, Enum.take(hand, -1))
    else Utils.serialize_hand(hand, socket.assigns.calls) end
    socket = socket
    |> assign(:hand, hand)
    |> assign(:hand_str, hand_str)
    {:noreply, socket}
  end
  def handle_event("remove_hand_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    hand = List.delete_at(socket.assigns.hand, ix)
    hand_str = Utils.serialize_hand(hand, socket.assigns.calls)
    socket = socket
    |> assign(:hand, hand)
    |> assign(:hand_str, hand_str)
    {:noreply, socket}
  end
  def handle_event("include_hand_tile", %{"index" => index}, socket) when socket.assigns.selected_call_button != nil do
    {ix, _} = Integer.parse(index)
    new_selections = [ix | socket.assigns.call_selection_ixs]
    button = socket.assigns.call_buttons[socket.assigns.selected_call_button]
    call_length = 1 + length(Map.get(button, "call", [nil, nil, nil]) |> Enum.at(0))
    if length(new_selections) == call_length do
      call_tiles = Enum.map(new_selections, &Enum.at(socket.assigns.hand, &1))
      [called_tile | call_choice] = Enum.map(call_tiles, &Utils.to_tile/1)
      style = Map.get(button, "call_style", %{})
      style = Map.get(style, "kamicha", Map.get(style, "self", nil))
      new_call_tiles = if style != nil do Utils.style_call(style, call_choice, called_tile) else [called_tile | call_choice] end
      new_call_tiles = if Enum.all?(new_call_tiles, &Utils.has_attr?(&1, "facedown")) do
        [called_tile | call_choice]
      else new_call_tiles end
      new_call = {socket.assigns.selected_call_button, new_call_tiles}
      hand_length = socket.assigns.hand_length - call_repr_size(call_length)
      hand = socket.assigns.hand -- call_tiles
      calls = [new_call | socket.assigns.calls]
      hand_str = if length(hand) > hand_length do
        Utils.serialize_hand(Enum.drop(hand, -1), calls, Enum.take(hand, -1))
      else Utils.serialize_hand(hand, calls) end
      socket = socket
      |> assign(:hand, hand)
      |> assign(:calls, calls)
      |> assign(:hand_str, hand_str)
      |> assign(:selected_call_button, nil)
      |> assign(:call_selection_ixs, [])
      |> assign(:hand_length, hand_length)
      {:noreply, socket}
    else
      socket = assign(socket, :call_selection_ixs, new_selections)
      {:noreply, socket}
    end
  end
  def handle_event("include_hand_tile", _assigns, socket), do: {:noreply, socket}
  def handle_event("exclude_hand_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    socket = assign(socket, :call_selection_ixs, List.delete(socket.assigns.call_selection_ixs, ix))
    {:noreply, socket}
  end
  def handle_event("select_call_button", %{"name" => name}, socket) do
    socket = assign(socket, :selected_call_button, name)
    {:noreply, socket}
  end
  def handle_event("deselect_call_button", _assigns, socket) do
    socket = assign(socket, :selected_call_button, nil)
    socket = assign(socket, :call_selection_ixs, [])
    {:noreply, socket}
  end
  def handle_event("remove_call", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    {_name, call} = Enum.at(socket.assigns.calls, ix, {nil, []})
    call = Utils.remove_attr(call, ["_sideways", "_facedown"])
    call_size = call_repr_size(length(call))
    call = Enum.take(call, call_size)
    
    hand_length = socket.assigns.hand_length
    {hand, winning_tiles} = Enum.split(socket.assigns.hand, hand_length)
    hand = hand ++ call ++ Enum.take(winning_tiles, 1)
    calls = List.delete_at(socket.assigns.calls, ix)

    hand_length = socket.assigns.hand_length + call_size
    hand_str = if length(hand) > hand_length do
      Utils.serialize_hand(Enum.take(hand, hand_length), calls, Enum.at(hand, hand_length))
    else Utils.serialize_hand(hand, calls) end
    socket = socket
    |> assign(:hand_length, hand_length)
    |> assign(:hand, hand)
    |> assign(:calls, calls)
    |> assign(:hand_str, hand_str)
    {:noreply, socket}
  end

  # for yaku_selection_component
  @dirs ["east", "south", "west", "north"]
  def handle_event("options_changed", %{"round" => round, "seat" => seat, "pot" => pot, "honba" => honba}, socket) do
    available_seats = socket.assigns.state.available_seats
    round_num = Enum.find_index(@dirs, & &1 == round)
    seat_num = Enum.find_index(@dirs, & &1 == seat)
    kyoku = if is_integer(round_num) do
      round_num * length(available_seats)
    else socket.assigns.state.kyoku end
    seat = if is_integer(seat_num) do
      String.to_existing_atom(seat)
    else socket.assigns.seat end
    pot = case Integer.parse(pot) do
      {pot, _rest} -> pot
      :error -> socket.assigns.state.pot
    end
    honba = case Integer.parse(honba) do
      {honba, _rest} -> honba
      :error -> socket.assigns.state.honba
    end
    result = %{kyoku: kyoku, pot: pot, honba: honba}
    socket = assign(socket, :state, Map.merge(socket.assigns.state, result))
    socket = assign(socket, :seat, seat)
    {:noreply, socket}
  end
  def handle_event("toggle_yaku", %{"index" => index, "selected" => selected}, socket) do
    selected = selected == "true"
    case Integer.parse(index) do
      {ix, _rest} -> 
        socket = assign(socket, :yaku, List.update_at(socket.assigns.yaku, ix, &Map.put(&1, :selected, not selected)))
        {:noreply, socket}
      :error -> {:noreply, socket}
    end
  end
  def handle_event("change_yaku_value", %{"index" => index, "yaku-value" => value}, socket) do
    with {ix, _rest} <- Integer.parse(index),
         {value, _rest} <- Integer.parse(value) do {ix, value} end
    |> case do
      {ix, value} ->
        socket = assign(socket, :yaku, List.update_at(socket.assigns.yaku, ix, &Map.put(&1, :value, value)))
        {:noreply, socket}
      :error -> {:noreply, socket}
    end
  end
  def handle_event("clear_yaku", _assigns, socket) do
    yaku = socket.assigns.yaku
    socket = assign(socket, :yaku, Enum.map(yaku, &Map.put(&1, :selected, false)))
    {:noreply, socket}
  end
  def handle_event("change_minipoints_value", %{"value" => minipoints}, socket) do
    case Integer.parse(minipoints) do
      {minipoints, _rest} -> {:noreply, assign(socket, :minipoints, minipoints)}
      :error -> {:noreply, socket}
    end
  end

  def handle_event("ready_for_next_round", _assigns, socket) do
    socket = if socket.assigns.state.visible_screen == :winner do
      assign(socket, :state, %{socket.assigns.state | visible_screen: :scores})
    else
      assign(socket, :state, %{socket.assigns.state | visible_screen: nil})
    end
    {:noreply, socket}
  end

  def handle_event("submit_hand", assigns, socket) do
    # load the hand from hand_str if it differs
    hand_str = Map.get(assigns, "hand_str")
    socket = if hand_str != socket.assigns.hand_str do
      {hand, calls, winning_tile} = Utils.deserialize_hand(hand_str, socket.assigns.rules_ref)
      hand_length = min(17, Rules.get(socket.assigns.rules_ref, "starting_tiles", 13))
      hand_length = hand_length - Enum.sum(Enum.map(calls, &call_repr_size(length(elem(&1, 1)))))
      hand = Enum.take(hand, hand_length) ++ if winning_tile != nil do [winning_tile] else [] end
      socket
      |> assign(:hand, hand)
      |> assign(:calls, calls)
      |> assign(:selected_call_button, nil)
      |> assign(:call_selection_ixs, [])
      |> assign(:hand_length, hand_length)
      |> assign(:hand_str, hand_str)
    else socket end
    cond do
      Map.has_key?(assigns, "clear") ->
        socket = assign(socket, :hand_str, "")
        socket = assign(socket, :hand, [])
        socket = assign(socket, :calls, [])
        {:noreply, socket}
      Map.has_key?(assigns, "generate") ->
        state = socket.assigns.state
        hand_length = socket.assigns.hand_length
        socket = if socket.assigns.generating_processes > 0 do socket else
          socket
          |> assign(:generating_processes, 5)
          |> start_async(:load_generated_hand_abort, fn -> Process.sleep(5000) end)
          |> start_async(:load_generated_hand_1, fn -> generate_new_hand_v2(state, hand_length) end)
          |> start_async(:load_generated_hand_2, fn -> generate_new_hand_v2(state, hand_length) end)
          |> start_async(:load_generated_hand_3, fn -> generate_new_hand_v2(state, hand_length) end)
          |> start_async(:load_generated_hand_4, fn -> generate_new_hand_v2(state, hand_length) end)
          |> start_async(:load_generated_hand_5, fn -> generate_new_hand_v2(state, hand_length) end)
        end
        |> assign(:generating, true)
        |> load_pregenerated_hand()
        {:noreply, socket}
      Map.has_key?(assigns, "ron") or Map.has_key?(assigns, "tsumo") ->
        # silent 4MB limit
        if byte_size(socket.assigns.config) <= 4 * 1024 * 1024 do
          state = Map.put(socket.assigns.state, :available_seats, case Rules.get(socket.assigns.state.rules_ref, "num_players", 4) do
            1 -> [:east]
            2 -> [:east, :west]
            3 -> [:east, :south, :west]
            4 -> [:east, :south, :west, :north]
          end)
          seat = if socket.assigns.seat not in state.available_seats do :east else socket.assigns.seat end
          state = state
          |> Map.put(:ruleset, socket.assigns.ruleset)
          |> Map.put(:players, Map.new(state.available_seats, fn seat -> {seat, %Player{}} end))
          |> Map.put(:marking, Map.new(state.available_seats, fn seat -> {seat, []} end))
          |> Map.put(:config, socket.assigns.config)
          |> Map.put(:room_code, "scoringtest_" <> String.slice(socket.assigns.session_id, 0..7))
          |> Map.put(:rules_ref, socket.assigns.rules_ref)
          |> Map.put(:messages_states, Map.new([{seat, [{socket.assigns.session_id, socket.assigns.messages_state}]}]))
          |> GameState.initialize_new_round()
          is_ron? = Map.has_key?(assigns, "ron")    
          hand = Enum.map(socket.assigns.hand, &Utils.to_tile(&1))
          calls = socket.assigns.calls
          selected_yaku = get_selected_yaku(socket.assigns.yaku)
          minipoints = socket.assigns.minipoints
          socket = socket
          |> start_async(:put_state, fn -> score_hand(state, seat, hand, calls, is_ron?, selected_yaku, minipoints) end)
          |> assign(:loading, true)
          {:noreply, socket}
        else
          {:noreply, socket}
        end
      true ->
        {:noreply, socket}
    end
  end

  def handle_event(_event, _assigns, socket) do
    {:noreply, socket}
  end

  def handle_async(:load_generated_hand_1, {:ok, result}, socket), do: {:noreply, socket |> load_generated_hand(result) |> load_pregenerated_hand()}
  def handle_async(:load_generated_hand_2, {:ok, result}, socket), do: {:noreply, socket |> load_generated_hand(result) |> load_pregenerated_hand()}
  def handle_async(:load_generated_hand_3, {:ok, result}, socket), do: {:noreply, socket |> load_generated_hand(result) |> load_pregenerated_hand()}
  def handle_async(:load_generated_hand_4, {:ok, result}, socket), do: {:noreply, socket |> load_generated_hand(result) |> load_pregenerated_hand()}
  def handle_async(:load_generated_hand_5, {:ok, result}, socket), do: {:noreply, socket |> load_generated_hand(result) |> load_pregenerated_hand()}
  def handle_async(:load_generated_hand_abort, {:ok, _}, socket), do: {:noreply, socket |> assign(:generating, false) |> assign(:generating_processes, 0)}

  def handle_async(:put_state, {:ok, state}, socket) do
    socket = socket
    |> assign(:state, state)
    |> assign(:loading, false)
    {:noreply, socket}
  end

  def handle_async(_id, _result, socket) do
    # IO.inspect({id, result}, label: "handle_async")
    {:noreply, socket}
  end

  # :"ETS-TRANSFER" is sent when we inherit a new rules_ref
  def handle_info({:"ETS-TRANSFER", rules_ref, _from_pid, _extra}, socket) do
    # make a clone after applying config
    ruleset = Rules.get(rules_ref, :ruleset, nil)
    # check if it's a different ruleset
    # reset mods and other state if so
    socket = if ruleset != socket.assigns.ruleset do
      IO.puts("Switching ruleset from #{socket.assigns.ruleset} to #{ruleset}")
      socket = socket
      |> assign(:ruleset, ruleset)
      |> assign(:switching_ruleset, true)
      # get mod list
      default_mods = Rules.get(rules_ref, "default_mods", [])
      {mods, categories} = Rules.parse_available_mods(Rules.get(rules_ref, "available_mods", []), default_mods)
      # mock room state
      room_state = %{
        scoring_test: true,
        ruleset: ruleset,
        mods: mods,
        categories: categories,
        room_code: socket.assigns.uuid,
        rules_ref: rules_ref,
        rules_pid: nil,
      }
      socket = assign(socket, :room_state, RoomState.start_update_rules_task(room_state))
      socket
    else
      socket = if socket.assigns.switching_ruleset do
        hand_length = min(17, Rules.get(rules_ref, "starting_tiles", 13))
        socket
        |> assign(:hand_length, hand_length)
        |> assign(:hand, socket.assigns.hand |> Enum.take(hand_length + 1))
        |> assign(:calls, [])
        |> assign(:call_selection_ixs, [])
        |> assign(:call_buttons, %{})
        |> assign(:selected_call_button, nil)
        |> assign(:switching_ruleset, false)
      else socket end
      ruleset_json = Rules.get(rules_ref, :ruleset_json, nil)
      |> JQ.query_string_with_string!(ModLoader.convert_to_jq(socket.assigns.config))
      {:ok, rules_ref} = Rules.load_rules(ruleset_json, ruleset)

      # IO.puts("Dropping old rules_ref (length #{String.length(Rules.get(socket.assigns.rules_ref, :ruleset_json, "{}"))})")
      if socket.assigns.rules_ref != nil do
        try do
          :ets.delete(socket.assigns.rules_ref)
        rescue
          _err -> :ok
        end
      end

      socket = assign(socket, :rules_ref, rules_ref)
      # IO.puts("Adding new rules_ref (length #{String.length(Rules.get(socket.assigns.rules_ref, :ruleset_json, "{}"))})")

      hand_length = min(17, Rules.get(rules_ref, "starting_tiles", 13))
      socket = socket
      |> assign(:hand_length, hand_length)
      |> assign(:hand, socket.assigns.hand |> Enum.take(hand_length + 1))

      wall = Rules.get(rules_ref, "wall", [])
      socket = assign(socket, :tiles, Utils.sort_tiles(Enum.uniq(Enum.map(wall, &Utils.to_tile/1))))
      call_buttons = Rules.get(rules_ref, "buttons", [])
      |> Enum.filter(fn {_name, button} -> Map.has_key?(button, "call") end)
      call_button_display_names = call_buttons
      |> Enum.map(fn {_name, button} -> Map.get(button, "display_name", "") end)
      |> Enum.frequencies()
      call_buttons = call_buttons
      |> Map.new(fn {name, button} ->
        display_name = Map.get(button, "display_name", "")
        if call_button_display_names[display_name] > 1 do
          {name, Map.put(button, "disambiguate", name)}
        else {name, button} end
      end)
      socket = assign(socket, :call_buttons, call_buttons)

      socket = retrieve_yaku_lists(socket)

      state = socket.assigns.state
      |> Map.put(:rules_ref, rules_ref)
      |> Map.put(:rules_text, %{})
      |> Map.put(:rules_text_order, [])
      |> Map.put(:players, Map.new([:east, :south, :west, :north], fn seat -> {seat, %Player{}} end))
      |> Actions.trigger_event("after_initialization", %{seat: :east}) # to populate rules tabs
      |> Actions.trigger_event("after_start", %{seat: :east}) # to populate tile alliases
      socket = assign(socket, :state, state)
      socket = assign(socket, :rules_text, state.rules_text)
      socket = assign(socket, :rules_text_order, state.rules_text_order)
      socket = assign(socket, :ruleset_json, Rules.get(rules_ref, :ruleset_json, "{}"))
      socket
    end
    {:noreply, socket}
  end

  def handle_info(%{topic: topic, event: "messages_updated", payload: %{"state" => state}}, socket) do
    if topic == "messages:" <> socket.assigns.session_id do
      socket = assign(socket, :messages, state.messages)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:reindex_hand, from, to}, socket) do
    hand = socket.assigns.hand
    n = length(hand)
    if n >= 1 do
      # force_rerender? = from >= n # TODO not sure how to fix moving from winning tile to other side of call
      from = min(from, n-1)
      to = min(to, n-1)
      {l1, [tile | r1]} = Enum.split(hand, from)
      {l2, r2} = Enum.split(l1 ++ r1, to)
      new_hand = l2 ++ [tile] ++ r2
      socket = assign(socket, :hand, new_hand)
      {:noreply, socket}
    else {:noreply, socket} end
  end

  def handle_info(_info, socket), do: {:noreply, socket}

  def handle_params(params, _uri, socket) do
    socket = if connected?(socket) do
      switch_to_ruleset(socket, Map.get(params, "ruleset", "riichi"))
    else socket end
    {:noreply, socket}
  end

  # since we call `after_start` and that might call actions like `draw`
  # which calls `GenServer.cast` with a message like `:calculate_playable_indices`
  # we need this to handle the message (i.e. not crash)
  def handle_cast(_msg, state), do: {:noreply, state}

end
