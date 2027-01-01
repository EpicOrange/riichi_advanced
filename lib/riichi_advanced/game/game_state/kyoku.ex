defmodule RiichiAdvanced.GameState.Kyoku do
  alias RiichiAdvanced.GameState.Actions
  alias RiichiAdvanced.GameState.American
  alias RiichiAdvanced.GameState.Buttons
  alias RiichiAdvanced.GameState.Log
  alias RiichiAdvanced.GameState.Payment
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.GameState.Scoring
  alias RiichiAdvanced.GameState.ScoringOld
  alias RiichiAdvanced.Match
  alias RiichiAdvanced.Riichi
  alias RiichiAdvanced.Types
  alias RiichiAdvanced.Types.Transaction
  alias RiichiAdvanced.Utils
  import RiichiAdvanced.GameState
  require Logger

  @type seat() :: Types.seat()

  defp start_timer(state) do
    state = Map.put(state, :timer, Rules.get(state.rules_ref, "win_timer", 30))
    state = update_all_players(state, fn seat, player -> %{ player | ready: is_pid(Map.get(state, seat)) } end)
    state = broadcast_timer(state)
    
    state = cond do
      state.log_loading_mode ->
        GenServer.cast(self(), :tick_timer)
        state
      true ->
        Debounce.apply(state.timer_debouncer)
        state
    end
    state
  end

  def timer_finished(state) do
    cond do
      state.visible_screen == :winner and state.winner_index + 1 < map_size(state.winners) -> # need to see next winner screen
        # show the next winner
        state = Map.update!(state, :winner_index, & &1 + 1)
        state = start_timer(state)
        state
      state.visible_screen == :winner -> # need to see score exchange screen
        winner = state.winners[state.winner_index]
        if is_map(winner) and Map.has_key?(winner, :processed) do
          # already saw the score exchange screen, skip to end
          state = finish_viewing_score_screen(state)
          state
        else
          # show score exchange screen for this win
          state = Map.put(state, :visible_screen, :scores)
          # next time we're on the winner screen, show the next winner
          state = Map.update!(state, :winner_index, & &1 + 1)
          # reset timer
          state = start_timer(state)
          state
        end
      state.visible_screen == :scores -> # finished seeing the score exchange screen
        finish_viewing_score_screen(state)
      true ->
        IO.puts("timer_finished() called; unsure what the timer was for")
        state
    end
  end

  # only true if it's bloody end and there are at least 2 players left
  def should_continue_round?(state) do
    Rules.get(state.rules_ref, "bloody_end", false)
      and length(state.available_seats) - length(state.winner_seats) >= 2
      and state.round_result not in [:exhaustive_draw, :abortive_draw, :end_game]
  end

  def calculate_delta_scores(state) when state.round_result == :win do
    winners = Enum.sort_by(state.winners, fn {seat, _winner} -> Utils.atamahane_order(state.turn, seat) end)
    state = for {seat, winner} <- winners, state.winners[seat].needs_after_win, reduce: state do
      state ->
        context = Map.put(winner, :winner_seat, seat)
        state = Actions.trigger_event(state, "after_win", context)

        # send message that prints out yaku and displayed score
        push_message(state, player_prefix(state, context.seat) ++ [
          %{text: "scored a %{score}-point hand", vars: %{score: context.displayed_score}},
        ] ++ if not Enum.empty?(context.yaku) and state.players[seat].hand_revealed do
          [%{text: "with yaku:"}] ++ Utils.print_yaku(context.yaku)
        else [] end)

        state = put_in(state.winners[seat].needs_after_win, false)
        state
    end

    {state, delta_scores, delta_scores_reason} = Scoring.adjudicate_win_scoring(state)
    state = Map.put(state, :delta_scores, delta_scores)
    state = Map.put(state, :delta_scores_reason, delta_scores_reason)

    # run after_scoring actions
    state = for {_seat, winner} <- state.winners, not Map.has_key?(winner, :processed), reduce: state do
      state -> Actions.trigger_event(state, "after_scoring", winner)
    end
    state
  end
  def calculate_delta_scores(state) do
    state = Map.put(state, :delta_scores, %{})
    if not should_continue_round?(state) do
      {state, delta_scores, delta_scores_reason} = Scoring.adjudicate_draw_scoring(state)
      state = Map.put(state, :delta_scores, delta_scores)
      state = if state.delta_scores_reason == nil do
        Map.put(state, :delta_scores_reason, delta_scores_reason)
      else state end
      # run after_scoring actions
      state = Actions.trigger_event(state, "after_scoring", %{seat: state.turn})
      state
    else
      # run after_scoring actions
      state = Actions.trigger_event(state, "after_scoring", %{seat: state.turn})
      state
    end
  end

  def finish_viewing_score_screen(state) when not state.log_seeking_mode and state.winner_index < length(state.winners) do
    # need to view yaku, go to winner screen
    state = Map.put(state, :visible_screen, :winner)
    state = broadcast_timer(state)
    state
  end
  def finish_viewing_score_screen(state) do
    # # clear pot
    # # but only if ezaki hitomi hasn't cleared it already and set it to their bet
    # state = if state.round_result == :win and not Enum.any?(state.players, fn {_seat, player} -> "ezaki_hitomi_bet_instead" in player.status end) do
    #   IO.inspect("Clearing pot")
    #   Map.put(state, :pot, 0)
    # else state end

    # apply delta scores
    state = update_all_players(state, fn seat, player -> %{ player | score: player.score + state.delta_scores[seat] } end)

    # run before_start actions
    # we need to run it here instead of in initialize_new_round
    # so that it can impact e.g. tobi calculations and log
    do_next_round? = not should_continue_round?(state)
    state = if do_next_round? do
      Actions.trigger_event(state, "before_start", %{seat: state.turn})
    else state end


    # log game, unless we are viewing a log or if this is a tutorial
    state = if not state.log_seeking_mode and state.forced_events == nil and not Rules.get(state.rules_ref, "no_log", false) do
      IO.puts("Logging game #{state.ref}")
      Log.output_to_file(state)
      state
    else state end
    |> Log.finalize_kyoku()

    # finish or initialize new round if needed
    state = if do_next_round? do
      if should_end_game?(state) do
        finalize_game(state)
      else
        if not state.log_seeking_mode do
          # update starting score for the round
          state = update_all_players(state, fn _seat, player -> %{ player | start_score: player.score } end)
          # clear delta scores
          state = Map.put(state, :delta_scores, %{})

          state = Map.put(state, :visible_screen, nil)
          # add to kyoku based on next dealer's seat
          dealer = Riichi.get_east_player_seat(state.kyoku, state.available_seats)
          kyoku = state.kyoku + case Utils.get_relative_seat(dealer, state.next_dealer) do
            :shimocha -> 1
            :toimen   -> 2
            :kamicha  -> 3
            :self     -> 0
          end
          state
          |> Map.put(:kyoku, kyoku)
          |> initialize_new_round()
        else
          if not state.log_loading_mode do
            # seek to the next round
            [{log_control_state, _}] = Utils.registry_lookup("log_control_state", state.ruleset, state.room_code)
            GenServer.cast(log_control_state, {:seek, state.kyoku + 1, -1})
            state
          else state end
        end
      end
    else 
      # instead, continue the round
      state = Map.put(state, :visible_screen, nil)
      state = Map.put(state, :game_active, true)
      state = Map.put(state, :txns, [])

      # trigger before_continue actions
      state = Actions.trigger_event(state, "before_continue", %{seat: state.turn})

      state = Actions.resume_deferred_actions(state)
      state = Buttons.recalculate_buttons(state)
      notify_ai(state)
      state
    end
    state
  end

  @spec win(any(), :east | :south | :west | :north, :discard | :draw | :call | :second_discard, binary() | nil, list()) :: any()
  def win(state, seat, win_source, scoring_key, additional_yaku \\ []) do
    state = Map.put(state, :round_result, :win)

    # reset animation (and allow discarding again, in bloody end rules)
    state = update_all_players(state, fn _seat, player -> %{ player | last_discard: nil } end)

    state = Map.put(state, :game_active, false)
    dealer = Riichi.get_east_player_seat(state.kyoku, state.available_seats)
    state = Map.put(state, :next_dealer, Utils.get_next_player_turn(dealer, state.available_seats))

    # populate state.winners
    state = calculate_winner_details_v2(state, seat, win_source, scoring_key, additional_yaku)

    hand = (state.players[seat].hand ++ Enum.flat_map(state.players[seat].calls, &Utils.call_to_tiles/1))
    |> Utils.sort_tiles()

    winner = state.winners[seat]
    push_message(state, player_prefix(state, seat) ++ [%{
      text: if state.players[seat].hand_revealed do
        "called %{call} on %{tile} with hand %{hand}"
      else
        "called %{call} on %{tile}"
      end,
      vars: %{
        call: {:text, "#{String.downcase(winner.winning_tile_text)}", %{bold: true}},
        tile: {:tile, winner.winning_tile},
        hand: {:hand, hand}
      }
    }])

    bloody_end? = Rules.get(state.rules_ref, "bloody_end", false)
    hand_hidden? = not state.players[seat].hand_revealed
    not_enough_winners? = length(state.available_seats) - length(state.winner_seats) > 1
    state = if bloody_end? and hand_hidden? and not_enough_winners? do
      Map.put(state, :visible_screen, :scores)
    else
      Map.put(state, :visible_screen, :winner)
    end
    # calculate_delta_scores is run by adjudicate_actions
    # this is so we can support double ron by calling win twice,
    #   then calculate_delta_scores once
    state = start_timer(state)

    state
  end

  def check_after_win(state) do
    if state.round_result == :win do
      prev_active = state.game_active
      state = Map.put(state, :game_active, true)
      state = calculate_delta_scores(state) # this calls after_win
      state = Map.put(state, :game_active, prev_active)
      state
    else state end
  end

  def exhaustive_draw(state, _draw_name, scoring_key) do
    state = Map.put(state, :round_result, :exhaustive_draw)

    push_message(state, [%{text: "Game ended by exhaustive draw"}])

    # run before_exhaustive_draw actions
    state = Actions.trigger_event(state, "before_exhaustive_draw", %{seat: state.turn})

    # reset animation
    state = update_all_players(state, fn _seat, player -> %{ player | last_discard: nil } end)

    # continue only if we didn't call any win action in before_exhaustive_draw
    state = if state.round_result == :exhaustive_draw do
      # if scoring key is not nil, then run that now before we score
      state = if scoring_key != nil do
        # make everyone responsible for everyone else
        state = for recipient <- state.available_seats,
                    payer <- state.available_seats,
                    recipient != payer,
                    reduce: state do
          state -> update_in(state.players[recipient].responsibilities, &Map.put(&1, payer, []))
        end
        cxt = %{
          seat: state.turn,
          yaku: [],
          scoring_key: scoring_key,
        }
        scoring_logic_actions = Rules.get(state.rules_ref, "scoring_logic", %{}) |> Map.get(cxt.scoring_key, [])
        Actions.run_actions(state, scoring_logic_actions, cxt)
      else state end

      state = Map.put(state, :game_active, false)

      dealer = Riichi.get_east_player_seat(state.kyoku, state.available_seats)
      state = Map.put(state, :next_dealer, Utils.get_next_player_turn(dealer, state.available_seats))

      state = if state.winner_index < map_size(state.winners) do
        # with bloody end rules enabled, winners might not have been shown
        # so show winner screen if needed
        Map.put(state, :visible_screen, :winner)
      else
        # otherwise show score exchange screen as normal
        Map.put(state, :visible_screen, :scores)
      end
      state = calculate_delta_scores(state)
      state = start_timer(state)
      state
    else state end
    state
  end

  def abortive_draw(state, draw_name) do
    state = Map.put(state, :round_result, :abortive_draw)
    IO.puts("Abort")

    push_message(state, [%{text: "Game ended by abortive draw: (%{draw_name})", vars: %{draw_name: draw_name}}])

    # run before_abortive_draw actions
    state = Actions.trigger_event(state, "before_abortive_draw", %{seat: state.turn})

    # reset animation
    state = update_all_players(state, fn _seat, player -> %{ player | last_discard: nil } end)

    state = Map.put(state, :game_active, false)

    delta_scores = Map.new(state.players, fn {seat, _player} -> {seat, 0} end)
    state = Map.put(state, :delta_scores, delta_scores)
    state = Map.put(state, :delta_scores_reason, if draw_name do draw_name else "Abortive Draw" end)
    dealer = Riichi.get_east_player_seat(state.kyoku, state.available_seats)
    state = Map.put(state, :next_dealer, Utils.get_next_player_turn(dealer, state.available_seats))

    # run after_scoring actions
    state = Actions.trigger_event(state, "after_scoring", %{seat: state.turn})

    state = Map.put(state, :visible_screen, :scores)
    state = calculate_delta_scores(state)
    state = start_timer(state)

    state
  end

  def should_end_game?(state) do
    forced = state.round_result == :end_game # e.g. tobi
    max_rounds = Rules.get(state.rules_ref, "max_rounds", :infinity)
    past_max_rounds = state.kyoku >= max_rounds - 1
    forced or if Rules.has_key?(state.rules_ref, "sudden_death_goal") do
      above_goal = Enum.any?(state.players, fn {_seat, player} -> player.score >= Rules.get(state.rules_ref, "sudden_death_goal") end)
      past_extra_max_rounds = state.kyoku >= max_rounds + 3
      (above_goal and past_max_rounds) or past_extra_max_rounds
    else past_max_rounds end
  end

  def finalize_game(state, silent \\ false) do
    # trigger before_conclusion actions
    state = Actions.trigger_event(state, "before_conclusion", %{seat: state.turn, silent: silent})

    # IO.puts("Game concluded")
    state = Map.put(state, :visible_screen, :game_end)
    state
  end

  defp separate_american_winner_hand(orig_hand, _orig_calls, _tile_behavior, _winning_tile, [], _all_am_yakus), do: orig_hand
  defp separate_american_winner_hand(orig_hand, orig_calls, tile_behavior, winning_tile, american_yaku, all_am_yakus) do
    {yaku_name, _value} = Enum.at(american_yaku, 0)
    # look for this yaku in the yaku list, and get arrangement from the match condition
    am_match_definitions = for yaku <- Enum.filter(all_am_yakus, & &1["display_name"] == yaku_name) do
      yaku["when"]
      |> Enum.filter(fn condition -> is_map(condition) and condition["name"] == "match" end)
      |> Enum.at(0)
      |> Map.get("opts")
      |> Enum.at(1)
      |> List.wrap()
    end |> Enum.concat()
    winning_tile = Utils.strip_attrs(winning_tile)
    arranged_hand = American.arrange_american_hand(am_match_definitions, Utils.strip_attrs(orig_hand, :salient) ++ [winning_tile], orig_calls, tile_behavior)
    if arranged_hand != nil do
      arranged_hand = arranged_hand
      |> Enum.intersperse([:"7x"])
      |> Enum.concat()
      winning_tile_ix = arranged_hand
      |> Enum.reverse()
      |> Enum.find_index(&Utils.same_tile(winning_tile, &1))
      winning_tile_ix = length(arranged_hand) - winning_tile_ix - 1
      winning_tile = Utils.add_attr(winning_tile, ["winning_tile", "am_winning_tile"])
      List.replace_at(arranged_hand, winning_tile_ix, winning_tile)
    else orig_hand end
  end

  @spec calculate_winner_details_v2(any(), seat(), :call | :discard | :draw | :second_discard | :worst_discard, binary() | nil, list()) :: any()
  def calculate_winner_details_v2(state, seat, win_source, scoring_key, additional_yaku \\ []) do
    # 3 step plan:
    # - calculate all possible joker assignments. for each assignment:
    #   - calculate yaku
    #   - score the yaku (according to scoring_logic)
    #   - obtain a set of txns
    # - take the set of txns that has the highest total score
    # - return that txn set instead of a winner object

    # check if we're dealer
    # handle ryuumonbuchi touka's scoring quirk
    score_as_dealer = "score_as_dealer" in state.players[seat].status
    if score_as_dealer do push_message(state, player_prefix(state, seat) ++ [%{text: "is treated as a dealer for scoring purposes (Ryuumonbuchi Touka)"}]) end
    is_dealer = score_as_dealer or Riichi.is_dealer?(seat, state.kyoku, state.available_seats)

    # if we're playing bloody end, record our opponents
    # TODO this is only used by ScoringOld, remove this once we remove that fallback in adjudicate_win_scoring
    # i.e. the one that says IO.puts("WARNING: using old scoring method to calculate delta scores")
    opponents = if Rules.get(state.rules_ref, "bloody_end", false) do
      Enum.reject(state.available_seats, fn dir -> Map.has_key?(state.winners, dir) or dir == seat end)
    else state.available_seats -- [seat] end

    # place an empty winner object first, so that modify_winner actions work as intended later on
    state = Map.update!(state, :winners, &Map.put(&1, seat, %{seat: seat}))
    state = Map.update!(state, :winner_seats, & &1 ++ [seat])

    winning_tiles = [get_winning_tile(state, seat, win_source)]
    is_tenhou? = winning_tiles == [nil]
    # if it's tenhou, add draw to hand
    state = if is_tenhou? do
      update_player(state, seat, &%{ &1 | hand: &1.hand ++ &1.draw |> Utils.remove_attr(["_draw"]), draw: []})
    else state end

    # push a message if it takes more than 0.5 seconds to return
    # (tenhou solver and joker solver are the same thing)
    # (but it wouldn't do to say "joker solver" when solving tenhou, and vice versa)
    notify_text = if is_tenhou? do "Running tenhou solver..." else "Running joker solver..." end
    notify_task = Task.async(fn -> :timer.sleep(500); push_message(state, [%{text: notify_text}]) end)

    {state, cxt} = Scoring.lazy_map_state_cxts(state, seat, winning_tiles, win_source, fn state, cxt ->
      {state, cxt} = try do
        cxt = Map.put(cxt, :additional_yaku, additional_yaku)
        Scoring.evaluate_state_cxt(state, cxt)
      rescue
        err -> Logger.error(Exception.format(:error, err, __STACKTRACE__))
      end
      cxt = Map.put(cxt, :scoring_key, scoring_key)
      # make a new txn in state.txns by running scoring_logic
      # also uses cxt to initialize state.winners[cxt.seat],
      # which is then modified via scoring_logic actions
      state = Payment.run_scoring_logic(state, cxt)
      {state, cxt}
    end)
    |> Payment.get_highest_scoring_txn(win_source == :worst_discard)
    |> case do
      nil -> {state, nil}
      ret -> ret
    end
    # kill the 0.5s timer if it's still sleeping
    if Task.yield(notify_task, 0) == nil do
      Task.shutdown(notify_task, :brutal_kill)
    end

    if cxt == nil do
      IO.puts("WARNING: tried to calculate_winner_details_v2 without a winning hand! hand was: #{inspect(state.players[seat].hand)}")
      state
    else
      # push message saying which joker maps to what, excluding obvious jokers
      smt_hand_calls = cxt.smt_hand ++ Enum.concat(cxt.smt_calls)
      if not Enum.empty?(cxt.nonobvious_joker_assignment) do
        joker_assignment_message = cxt.nonobvious_joker_assignment
        |> Enum.map_intersperse([%{text: ","}], fn {joker_ix, tile} -> [Utils.pt(Enum.at(smt_hand_calls, joker_ix)), %{text: "→"}, Utils.pt(tile)] end)
        |> Enum.concat()
        push_message(state, [%{text: "Using joker assignment"}] ++ joker_assignment_message)
      end

      # create a winner object
      score = if Rules.get(state.rules_ref, "scoring_logic", nil) != nil do
        state.txns |> Enum.filter(& &1.to == seat) |> Payment.consolidate_txns(true) |> Map.get(seat, %Transaction{}) |> Payment.get_txn_result()
      else
        {score, _points, _points2, _score_name} = ScoringOld.score_yaku(state, seat, cxt.yaku, [], is_dealer, win_source == :draw, cxt.minipoints)
        score
      end

      # # get assigned_hand and assigned_calls
      # # need to use smt_hand since it might be different from orig_hand in the case of tenhou
      # # still need to pass orig_calls in order to filter out flowers
      # {assigned_hand, assigned_calls, _, _} = JokerSolver.apply_joker_assignment(cxt.smt_hand, orig_calls, cxt.winning_tile, cxt.joker_assignment)

      # arrange the hand for display on yaku screen
      arranged_hand = Utils.sort_tiles(state.players[seat].hand, cxt.joker_assignment)

      winning_tile = cxt.winning_tile
      |> Utils.remove_attr(["discard", "draw", "highlight", "winning_tile"])
      |> Utils.add_attr(["winning_tile"])
      assigned_winning_tile = cxt.assigned_winning_tile
      |> Utils.remove_attr(["discard", "draw", "highlight", "winning_tile"])
      |> Utils.add_attr(["winning_tile"])
      arranged_winning_tile =
        with {id,  attrs1} <- winning_tile,
             {_id, attrs2} <- assigned_winning_tile,
             do: {id, attrs1 ++ attrs2}
      # we need to take the attributes from the assigned (no jokers) hand/calls and put them onto actual (jokers) hand/calls
      smt_hand = for {t1, t2} <- Enum.zip(cxt.smt_hand, cxt.assigned_hand ++ [arranged_winning_tile]) do
        {tile, attrs1} = Utils.to_attr_tile(t1)
        {_, attrs2} = Utils.to_attr_tile(t2)
        Utils.add_attr(tile, attrs1 ++ attrs2)
      end
      {flowers, calls} = Enum.split_with(cxt.assigned_calls, fn {call_name, _call} -> call_name in Riichi.flower_names() end)
      arranged_calls = for {c1, {name, c2}} <- Enum.zip(cxt.smt_calls, calls) do
        {name, for {t1, t2} <- Enum.zip(c1, c2) do
          {tile, attrs1} = Utils.to_attr_tile(t1)
          {_, attrs2} = Utils.to_attr_tile(t2)
          Utils.add_attr(tile, attrs1 ++ attrs2)
        end}
      end
      smt_calls = arranged_calls |> Enum.map(&Utils.call_to_tiles/1)
      
      # arrange the hand more nicely when you hover over it
      tile_behavior = state.players[seat].tile_behavior
      {separated_hand, separated_calls} = cond do
        state.log_seeking_mode -> {arranged_hand, state.players[seat].calls} # no need to arrange hands when running tests
        state.ruleset == "american" ->
          score_rules = Rules.get(state.rules_ref, "score_calculation", %{})
          arrange_american_yaku = Map.get(score_rules, "arrange_american_yaku", false)
          if arrange_american_yaku do
            hand = separate_american_winner_hand(
              state.players[seat].hand, state.players[seat].calls, tile_behavior, cxt.winning_tile,
              cxt.yaku, Rules.get(state.rules_ref, "yaku", []))
            {hand, []}
          else {arranged_hand, state.players[seat].calls} end
        true ->
          separated_hand = Match.separate_standard_winner_hand(
            smt_hand,
            smt_calls,
            state.players[seat].calls,
            tile_behavior,
            cxt.joker_assignment,
            Rules.get(state.rules_ref, :shanten_definitions).win
          )
          {separated_hand, arranged_calls}
      end

      score_rules = Rules.get(state.rules_ref, "score_calculation", %{})
      # hand_tile_count includes quads, flowers, but not winning tile
      hand_tile_count = length(state.players[seat].hand) + Enum.sum(Enum.map(state.players[seat].calls, fn {_name, call} -> length(call) end))
      winner = cxt
      |> Map.merge(%{
          # things that modify_winner modifies should be overwritten by current winner object
          displayed_score: score,
          score_denomination: Map.get(score_rules, "score_denomination", ""),
          point_name: Map.get(score_rules, "point_name", ""),
          point2_name: Map.get(score_rules, "point2_name", ""),
          shuugi_name: Map.get(score_rules, "shuugi_name", ""),
          minipoint_name: Map.get(score_rules, "minipoint_name", ""),
          right_display: cond do
            not Map.has_key?(score_rules, "right_display") -> nil
            score_rules["right_display"] == "points"       -> cxt.points
            score_rules["right_display"] == "points2"      -> cxt.points2
            score_rules["right_display"] == "shuugi"       -> cxt.shuugi
            score_rules["right_display"] == "minipoints"   -> cxt.minipoints
            true                                           -> nil
          end,
          right_display_name: cond do
            not Map.has_key?(score_rules, "right_display") -> nil
            score_rules["right_display"] == "points"       -> Map.get(score_rules, "point_name", "")
            score_rules["right_display"] == "points2"      -> Map.get(score_rules, "point2_name", "")
            score_rules["right_display"] == "shuugi"       -> Map.get(score_rules, "shuugi_name", "")
            score_rules["right_display"] == "minipoints"   -> Map.get(score_rules, "minipoint_name", "")
            true                                           -> nil
          end,
          winning_tile_text: case win_source do
            :draw           -> Map.get(score_rules, "win_by_draw_label", "")
            :second_discard -> Map.get(score_rules, "win_by_discard_label", "")
            :worst_discard  -> Map.get(score_rules, "win_by_discard_label", "")
            :discard        -> Map.get(score_rules, "win_by_discard_label", "")
            :call           -> Map.get(score_rules, "win_by_discard_label", "")
          end,
        })
      |> Map.merge(state.winners[seat])
      |> Map.merge(%{
          seat: seat,
          player: state.players[seat],
          yaku: cxt.yaku,
          score: score,
          opponents: opponents,
          # hand to show in the yaku screen
          arranged_hand: arranged_hand,
          arranged_calls: arranged_calls ++ flowers,
          smt_hand: smt_hand,
          smt_calls: smt_calls,
          nonflower_calls: calls,
          flowers: flowers,
          winning_tile: winning_tile,
          hand_tile_count: hand_tile_count,
          assigned_winning_tile: assigned_winning_tile,
          arranged_winning_tile: arranged_winning_tile,
          # hand to show on hover in the yaku screen
          separated_hand: separated_hand,
          separated_calls: separated_calls ++ flowers,
          # flag to check if after_win has been called for this winner
          needs_after_win: true,
        })
      state = update_in(state.winners, &Map.put(&1, seat, winner))
      state
    end
  end
end
