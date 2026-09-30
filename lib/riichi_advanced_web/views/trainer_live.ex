defmodule RiichiAdvancedWeb.TrainerLive do
  alias RiichiAdvanced.AIPlayer
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Actions
  alias RiichiAdvanced.GameState.American
  alias RiichiAdvanced.GameState.Buttons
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
    |> assign(:correct, false)
    |> assign(:seat, :east)
    |> assign(:state, %Game{
      ruleset: "riichi",
      room_code: "",
      winners: %{east: %{}},
      winner_seats: [:east],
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
    |> assign(:win_source, :discard)
    |> assign(:hand, [])
    |> assign(:hand_length, 13) # excludes winning tile
    |> assign(:calls, [])
    |> assign(:display_calls, [])
    |> assign(:call_selection_ixs, [])
    |> assign(:call_buttons, %{})
    |> assign(:selected_call_button, nil)
    |> assign(:rules_ref, nil)
    |> assign(:ruleset_json, "{}")
    |> assign(:hand_str, "")
    # |> assign(:hand, [:"4m", :"2m", :"3m", :"4p", :"4p", :"4p", :"5p", :"6p", :"7p", :"3s", :"4s", :"2s", :"2s", :"2s"])

    if connected?(socket) do
      uuid = Ecto.UUID.generate()
      socket = assign(socket, :uuid, uuid)
      {:ok, _pid} = Mutex.start_link(name: Utils.via_registry("mutex", "trainer", uuid))
      {:ok, _pid} = ExSMT.Solver.start_link(name: Utils.via_registry("smt_solver", "trainer", uuid), room_code: uuid, ruleset: "trainer")
      [{mutex, _}] = Utils.registry_lookup("mutex", "trainer", uuid)
      [{smt_solver, _}] = Utils.registry_lookup("smt_solver", "trainer", uuid)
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

  def render(assigns) do
    ~H"""
    <div id="container" phx-hook="ClickListener">
      <input id="tile-numbers-checkbox" type="checkbox" class="tile-numbers-checkbox" phx-update="ignore">
      <label for="tile-numbers-checkbox" class="game-bottom-element">123</label>
      <div class="trainer-container">
        <input id="show-mods" name="scoringtest-header" type="radio" phx-update="ignore">
        <input id="show-config" name="scoringtest-header" type="radio" phx-update="ignore">
        <input id="show-none" name="scoringtest-header" type="radio" phx-update="ignore" phx-click="save_mods">
        <header>
          <div><%= t(@lang, "Ruleset") %></div>
          <form>
            <select name="ruleset" class="ruleset-dropdown" phx-change="switch_ruleset">
              <%= for {ruleset, name, _desc} <- Constants.available_rulesets(), ruleset != "custom" do %>
                <%= if ruleset == @ruleset do %>
                  <option value={ruleset} selected><%= name %></option>
                <% else %>
                  <option value={ruleset}><%= name %></option>
                <% end %>
              <% end %>
            </select>
          </form>
          <label for="show-mods"><%= t(@lang, "Mods") %></label>
          <label for="show-config"><%= t(@lang, "Config") %></label>
          <label for="show-none"><%= t(@lang, "None") %></label>
        </header>
        <div class="trainer-hand-outer-container">
          <div class="seat-display"><%= t(@lang, "Seat:") %> <%= dt(@lang, Atom.to_string(@seat)) %></div>
          <div class="trainer-hand-container hand winning-hand">
            <%= for {tile, i} <- Enum.with_index(@hand) |> Enum.take(@hand_length) do %>
              <div class={tile |> Utils.to_tile() |> Utils.get_tile_class(-1, %{}, [])}></div>
            <% end %>
            <%= if length(@hand) < @hand_length do %>
              <%= for _i <- length(@hand)..(@hand_length - 1)//1 do %>
                <div class={"tile 1x"}></div>
              <% end %>
            <% end %>
            <%= for {{name, call}, i} <- Enum.with_index(@display_calls) do %>
              <div class={["call", (name == "_flowers" and length(call) > 3) && "winning-flowers"]}>
                <div class="flower-count" :if={name == "_flowers" and length(call) > 3}>&#215;<%= length(call) %></div>
                <div class={tile |> Utils.to_tile() |> Utils.get_tile_class(-1, %{}, [])} :for={tile <- call}></div>
              </div>
            <% end %>
            <%= if length(@hand) > @hand_length do %>
              <div class={@hand |> Enum.at(-1) |> Utils.to_tile() |> Utils.get_tile_class(-1, %{}, [])}></div>
            <% else %>
              <div class={"tile 1x"}></div>
            <% end %>
          </div>
          <%= if @win_source == :draw do %>
            <div class="win-source-display"><%= dt(@lang, Rules.get(@rules_ref, "score_calculation", %{}) |> Map.get("tsumo_name", "Tsumo")) %></div>
          <% else %>
            <div class="win-source-display"><%= dt(@lang, Rules.get(@rules_ref, "score_calculation", %{}) |> Map.get("ron_name", "Ron")) %></div>
          <% end %>
        </div>
        <div class="yaku-outer-container">
          <.live_component module={RiichiAdvancedWeb.YakuSelectionComponent}
            id="scoringtest-yaku"
            lang={@lang}
            ruleset={@ruleset}
            yaku={@yaku}
            yaku_list_names={@yaku_list_names}
            minipoints={@minipoints}
            minipoint_name={@minipoint_name} />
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
        <form phx-submit="submit_check" class="scoring-test-bottom-buttons">
          <input type="text" name="hand_str" value={@hand_str} readonly>
          <%= cond do %>
            <% @loading -> %>
              <button><%= t(@lang, "Checking...") %></button>
            <% @generating -> %>
              <button><%= t(@lang, "Generating...") %></button>
            <% @correct and @state.visible_screen != nil -> %>
              <button><%= t(@lang, "Correct!") %></button>
            <% @state.visible_screen != nil -> %>
              <button><%= t(@lang, "Incorrect!") %></button>
            <% true -> %>
              <button name="new_hand" class="shrink" type="submit"><%= t(@lang, "New Hand") %></button>
              <button name="check" type="submit" :if={@hand != []}><%= t(@lang, "Check") %></button>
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
    |> assign(:minipoint_name, Map.get(score_rules, "minipoint_name", "Fu"))
    socket
  end

  def score_hand(state, _seat, [], [], _is_ron?, _selected_yaku), do: state
  def score_hand(state, seat, hand, calls, is_ron?, selected_yaku) do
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
    payer = Utils.get_seat(seat, :toimen)
    state = if is_ron? do
      state
      |> GameState.update_player(seat, &%{ &1 | hand: hand, calls: calls })
      |> GameState.update_player(payer, &%{ &1 | discards: [winning_tile] })
      |> Actions.register_discard(payer, winning_tile, true, true)
    else
      state
      |> Actions.register_discard(payer, :"1m", true, true) # invalidate tenhou
      |> GameState.update_player(seat, &%{ &1 | hand: hand, calls: calls, draw: [winning_tile] })
    end
    |> Map.put(:wall_index, div(length(state.wall) + length(state.available_seats) * 13, 2)) # avoid haitei/houtei/early win
    win_source = if is_ron? do :discard else :draw end
    scoring_key = case Rules.get(state.rules_ref, "scoring_logic", %{}) do
      %{"ron" => _} -> if is_ron? do "ron" else "tsumo" end
      %{"win" => _} -> "win"
      _ -> nil
    end
    # score
    state = Kyoku.calculate_winner_details_v2(state, seat, win_source, scoring_key)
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

  defp skip_buttons(state) do
    for _ <- 1..4, reduce: state do
      state -> for {seat, player} <- state.players, reduce: state do
        state -> cond do
          not Enum.empty?(player.buttons) ->
            button = cond do
              "start_flower" in player.buttons -> "start_flower"
              "start_no_flower" in player.buttons -> "start_no_flower"
              "flower" in player.buttons -> "flower"
              "start_joker" in player.buttons -> "start_joker"
              "joker" in player.buttons -> "joker"
              "nukidora" in player.buttons -> "nukidora"
              "skip" in player.buttons -> "skip"
              true -> Enum.random(player.buttons)
            end
            Buttons.press_button(state, seat, button)
          not Enum.empty?(player.call_buttons) ->
            called_tile = player.call_buttons
            |> Map.keys()
            |> Enum.filter(fn tile -> not Enum.empty?(player.call_buttons[tile]) end)
            |> Enum.random()
            call_choice = Enum.random(player.call_buttons[called_tile])
            Buttons.press_call_button(state, seat, call_choice, called_tile)
          true -> state
        end
      end
    end
  end

  @removed_statuses MapSet.new(["initial_flowers", "match_start", "first_charleston", "charleston_right", "charleston_across", "charleston_left"])
  def generate_new_hand(starting_game_state, hand_length) do
    # the strategy is basically to draw and discard 100 times
    # using the default ai logic, until we win
    # if unsuccessful, try again up to 10 times
    state = starting_game_state
    state = Map.put(state, :kyoku, 0)
    seat = Enum.random(state.available_seats)
    win_source = Enum.random([:discard, :draw])
    shanten_definitions = Rules.get(state.rules_ref, :shanten_definitions)
    starting_ai_state = %{
      initialized: true,
      tsumogiri_bot: false,
      player: state.players[seat],
      shanten_definitions: shanten_definitions,
      shanten: :infinity,
    }
    min_han = Rules.get(state.rules_ref, "constants", %{}) |> Map.get("min_points", 0)
    han = Rules.get(state.rules_ref, "score_calculation", %{}) |> Map.get("point_name", "Han")
    {state, _ai_state} = Enum.reduce_while(1..10, nil, fn _i, _ ->
      # start a new round but clear everyone else's hand (so we can skip tenpai checks)
      state = GameState.initialize_new_round(starting_game_state)
      state = for seat2 <- state.available_seats, seat2 != seat, reduce: state do
        state -> GameState.update_player(state, seat2, &%{ &1 | hand: [], draw: [] })
      end
      state = for seat2 <- state.available_seats, reduce: state do
        state -> GameState.update_player(state, seat2, &%{ &1 | status: MapSet.difference(&1.status, @removed_statuses) })
      end
      # change to our turn, which should make us draw a tile
      # if not, force drawing a tile
      state = put_in(state.players[state.turn].draw, [])
      state = Actions.change_turn(state, seat)
      state = if Enum.empty?(state.players[seat].draw) do
        Actions.draw_tile(state, seat, 1)
      else state end
      state = Buttons.recalculate_buttons(state)
      ai_state = starting_ai_state
      {state, ai_state} = Enum.reduce_while(1..100, {state, ai_state}, fn _j, {state, ai_state} ->
        # deal with buttons
        state = skip_buttons(state)

        # recalculate playables
        player = state.players[seat]
        state = put_in(state.players[seat].cache.playable_indices, for {tile, ix} <- Enum.with_index(player.hand ++ player.draw), GameState.is_playable?(state, seat, tile, true) do ix end)

        player = state.players[seat]
        ai_state = Map.put(ai_state, :player, player)
        # check tenpai
        tenpai = ai_state.shanten == 0 or Match.match_hand(player.hand, [], shanten_definitions.tenpai, player.tile_behavior)
        wait = if tenpai do
          # grab the first wait we find that scores enough points
          waits = Match.get_waits(player.hand, [], shanten_definitions.win, player.tile_behavior)
          wait = Enum.find(Enum.drop(state.wall, state.wall_index), &Utils.has_matching_tile?(waits, [&1])
            and (state
              |> GameState.update_winning_tile(seat, win_source, fn _ -> &1 end)
              |> Scoring.seat_scores_points(han, min_han, 0, seat, [&1], win_source)))
          wait
        else nil end
        if wait != nil do
          state = GameState.update_player(state, seat, &%{ &1 | draw: [] })
          state = GameState.update_winning_tile(state, seat, win_source, fn _ -> wait end)
          scoring_logic = Rules.get(state.rules_ref, "scoring_logic")
          scoring_key = Enum.find([if win_source == :draw do "tsumo" else "ron" end, "win"], &Map.has_key?(scoring_logic, &1))
          state = Kyoku.win(state, seat, win_source, scoring_key)
          state = GameState.update_player(state, seat, &%{ &1 | draw: [wait] })
          state = Map.put(state, :win_source, win_source)
          state = Map.put(state, :timer, -1)
          state = Map.put(state, :visible_screen, nil)
          {:halt, {state, ai_state}}
        else
          params = %{
            seat: seat,
            player: player,
            open_riichis: GameState.get_open_riichi_hands(state),
            visible_tiles: GameState.get_visible_tiles(state, seat),
          }
          playables = AIPlayer.get_playables(ai_state, params, fn tile -> GameState.is_playable?(state, seat, tile, true) end)
          {{discard, index}, shanten} = cond do
            Enum.empty?(playables) ->
              Logger.error("No playables as #{seat}!")
              {{nil, 0}, :infinity}
            state.ruleset == "american" ->
              closest_american_hands = American.calculate_closest_american_hands(state, seat, 5)
              case AIPlayer.choose_american_discard(ai_state, playables, closest_american_hands) do
                {nil, _} -> {Enum.at(playables, -1), :infinity} # tsumogiri, or last playable tile
                t -> t
              end
            true ->
              case AIPlayer.choose_discard(ai_state, playables, params.visible_tiles) do
                {nil, _} -> {Enum.at(playables, -1), :infinity} # tsumogiri, or last playable tile
                t -> t
              end
          end
          state = Actions.play_tile(state, seat, discard, index, true)
          player = state.players[seat]
          if length(player.hand ++ player.draw) != hand_length do
            Logger.error("Failed to discard as #{seat}! State was:")
            RiichiAdvanced.LogControlState.print_game_state(%{game_state: state})
            state = Map.put(state, :win_source, nil)
            {:halt, {state, ai_state}}
          else
            state = Actions.advance_turn(state)
            # empty the rest of our discards for performance
            state = put_in(state.players[seat].pond, [discard])
            state = put_in(state.players[seat].discards, [discard])
            # take the next player's draw and put it into our hand, then make it our turn again
            draw = state.players[state.turn].draw
            state = put_in(state.players[state.turn].draw, [])
            state = GameState.update_player(state, seat, &%{ &1 | hand: &1.hand ++ &1.draw, draw: draw })
            state = put_in(state.players[seat].last_discard, nil) # allow double discarding
            state = put_in(state.turn, seat)
            ai_state = Map.put(ai_state, :shanten, shanten)
            {:cont, {state, ai_state}}
          end
        end
      end)
      if Map.get(state, :win_source) != nil do
        {:halt, {state, ai_state}}
      else {:cont, {state, ai_state}} end
    end)

    state = if Map.get(state, :win_source) != nil do state else starting_game_state end
    %{
      state: state,
      hand: Utils.sort_tiles(state.players[seat].hand ++ state.players[seat].draw),
      calls: state.players[seat].calls,
      display_calls: RiichiAdvancedWeb.WinWindowComponent.process_calls(state.players[seat].calls),
      win_source: win_source,
      seat: seat,
    }
  end
  
  def handle_event("back", _assigns, socket) do
    socket = push_navigate(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&ruleset=#{socket.assigns.ruleset}")
    {:noreply, socket}
  end

  def handle_event("double_clicked", _assigns, socket), do: {:noreply, socket}
  def handle_event("right_clicked", _assigns, socket), do: {:noreply, socket}
  def handle_event("change_language", %{"lang" => lang}, socket), do: {:noreply, assign(socket, :lang, lang)}
  def handle_event("switch_ruleset", %{"ruleset" => ruleset}, socket), do: {:noreply, push_patch(socket, to: ~p"/trainer?ruleset=#{ruleset}")}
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

  # for yaku_selection_component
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

  def handle_event("submit_check", assigns, socket) do
    cond do
      Map.has_key?(assigns, "new_hand") ->
        state = socket.assigns.state
        hand_length = socket.assigns.hand_length
        socket = socket
        |> start_async(:load_generated_hand, fn -> generate_new_hand(state, hand_length) end)
        |> assign(:generating, true)
        {:noreply, socket}
      Map.has_key?(assigns, "check") ->
        # silent 4MB limit
        if byte_size(socket.assigns.config) <= 4 * 1024 * 1024 do
          state = socket.assigns.state
          |> Map.put(:ruleset, socket.assigns.ruleset)
          |> Map.put(:config, socket.assigns.config)
          |> Map.put(:room_code, "scoringtest_" <> String.slice(socket.assigns.session_id, 0..7))
          |> Map.put(:rules_ref, socket.assigns.rules_ref)
          |> Map.put(:messages_states, %{east: [{socket.assigns.session_id, socket.assigns.messages_state}]})
          is_ron? = socket.assigns.win_source != :draw
          hand = Enum.map(socket.assigns.hand, &Utils.to_tile(&1))
          calls = socket.assigns.calls
          seat = socket.assigns.seat
          socket = socket
          |> start_async(:check_score, fn -> score_hand(state, seat, hand, calls, is_ron?, []) end)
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

  def handle_async(:check_score, {:ok, state}, socket) do
    selected_yaku = get_selected_yaku(socket.assigns.yaku) |> MapSet.new()
    winner = case Enum.at(state.winners, 0) do
      {_seat, winner} -> winner
      _ -> []
    end
    winner_yaku = MapSet.new(winner.yaku)
    han = Rules.get(socket.assigns.rules_ref, "score_calculation", %{}) |> Map.get("point_name", "Han")
    selected_yaku = selected_yaku |> Enum.map(fn {name, value} -> {name, [Enum.at(List.wrap(value), 0), han]} end)
    winner_yaku = winner_yaku |> Enum.map(fn {name, value} -> {name, [Enum.at(value, 0), han]} end)
    fu = winner.minipoints
    correct = selected_yaku == winner_yaku and (fu == 0 or fu == socket.assigns.minipoints)
    socket = socket
    |> assign(:state, state)
    |> assign(:loading, false)
    |> assign(:correct, correct)
    if correct do
      IO.puts("Correct! #{inspect(selected_yaku, limit: :infinity)}")
    else
      IO.puts("Incorrect! #{inspect(selected_yaku, limit: :infinity)} != #{inspect(winner_yaku, limit: :infinity)}")
    end
    {:noreply, socket}
  end

  def handle_async(:load_generated_hand, {:ok, result}, socket) do
    socket = assign(socket, result)
    socket = assign(socket, :generating, false)
    hand = Utils.strip_attrs(result.hand, :invisible)
    socket = assign(socket, :hand_str, Utils.serialize_hand(Enum.drop(hand, -1), result.calls, Enum.take(hand, -1)))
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
        |> assign(:display_calls, [])
        |> assign(:call_selection_ixs, [])
        |> assign(:call_buttons, %{})
        |> assign(:selected_call_button, nil)
        |> assign(:switching_ruleset, false)
      else socket end
      ruleset_json = Rules.get(rules_ref, :ruleset_json, nil)
      |> JQ.query_string_with_string!(ModLoader.convert_to_jq(socket.assigns.config))
      {:ok, rules_ref} = Rules.load_rules(ruleset_json, ruleset)

      # IO.puts("Dropping old rules_ref (length #{String.length(Rules.get(socket.assigns.rules_ref, :ruleset_json, "{}"))})")
      if socket.assigns.rules_ref != nil do :ets.delete(socket.assigns.rules_ref) end
      socket = assign(socket, :rules_ref, rules_ref)
      # IO.puts("Adding new rules_ref (length #{String.length(Rules.get(socket.assigns.rules_ref, :ruleset_json, "{}"))})")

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
      |> Map.put(:ruleset, ruleset)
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
