defmodule RiichiAdvanced.AIPlayer do
  alias RiichiAdvanced.GameState.Debug
  alias RiichiAdvanced.GameState.Marking
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.GameState.TileBehavior
  alias RiichiAdvanced.Match
  alias RiichiAdvanced.Riichi
  alias RiichiAdvanced.Utils
  use GenServer

  @ai_speed 4 # default

  def start_link(init_state) do
    GenServer.start_link(__MODULE__, init_state, name: init_state[:name])
  end

  def init(state) do
    state = Map.put(state, :initialized, false)
    if Debug.debug_fast_ai() do
      send(self(), :initialize)
    else
      :timer.apply_after(500, Kernel, :send, [self(), :initialize])
    end
    {:ok, state}
  end

  def get_playables(state, params, playability_check) do
    %{
      player: player,
      open_riichis: open_riichis,
    } = params
    playable_hand = player.hand
    |> Enum.with_index()
    playable_draw = player.draw
    |> Enum.with_index()
    |> Enum.map(fn {tile, i} -> {tile, i + length(player.hand)} end)
    playables = playable_hand ++ playable_draw
    |> Enum.filter(fn {tile, _i} -> playability_check.(tile) end)

    non_voided_playables = cond do
      "void_manzu" in player.status -> Enum.filter(playables, fn {tile, _i} -> Riichi.is_manzu?(tile) end)
      "void_pinzu" in player.status -> Enum.filter(playables, fn {tile, _i} -> Riichi.is_pinzu?(tile) end)
      "void_souzu" in player.status -> Enum.filter(playables, fn {tile, _i} -> Riichi.is_souzu?(tile) end)
      true -> []
    end

    playables = if Enum.empty?(non_voided_playables) do playables else non_voided_playables end
    # if anyone is open riichi, don't deal into them
    playables = if not state.tsumogiri_bot and not Enum.empty?(open_riichis) do
      danger_tiles = for {hand, calls, tile_behavior} <- open_riichis, into: MapSet.new() do
        Match.get_waits(hand, calls, state.shanten_definitions.win, tile_behavior)
        |> MapSet.new()
      end
      |> Enum.reduce(MapSet.new(), &MapSet.union/2)
      safe_playables = Enum.reject(playables, fn {tile, _i} -> Utils.has_matching_tile?([tile], danger_tiles) end)
      if Enum.empty?(safe_playables) do playables else safe_playables end
    else playables end
    playables
  end
  defp choose_playable_tile(tiles, playables) do
    if not Enum.empty?(playables) do
      playables = Enum.filter(playables, fn {tile, _ix} -> Enum.any?(tiles, &Utils.same_tile(tile, &1)) end)
      # prefer outer discards
      {yaochuuhai, rest} = Enum.split_with(playables, fn {tile, _ix} -> Riichi.is_yaochuuhai?(tile) end)
      {tiles28, rest} = Enum.split_with(rest, fn {tile, _ix} -> Riichi.is_num?(tile, 2) or Riichi.is_num?(tile, 8) end) 
      {tiles37, rest} = Enum.split_with(rest, fn {tile, _ix} -> Riichi.is_num?(tile, 3) or Riichi.is_num?(tile, 7) end) 
      for playable_tiles <- [yaochuuhai, tiles28, tiles37, rest], reduce: nil do
        nil -> if not Enum.empty?(playable_tiles) do Enum.random(playable_tiles) else nil end
        ret -> ret
      end
    else nil end
  end

  def choose_discard(state, playables, _visible_tiles) do
    if length(playables) > 1 do
      # the basic idea here is that if we're n-shanten,
      # we check what tiles let us get (n-1)-shanten
      # if none, then choose between tiles that let us maintain n-shanten
      hand = state.player.hand ++ state.player.draw
      calls = state.player.calls
      tile_behavior = state.player.tile_behavior
      shanten_definitions = [
        {-1, state.shanten_definitions.win},
        {0,  state.shanten_definitions.tenpai},
        {1,  state.shanten_definitions.iishanten},
        {2,  state.shanten_definitions.ryanshanten},
        {3,  state.shanten_definitions.sanshanten},
        {4,  state.shanten_definitions.suushanten},
        {5,  state.shanten_definitions.uushanten},
        {6,  state.shanten_definitions.roushanten}
      ]
      shanten = min(state.shanten, 6)

      # if there's any-tile jokers, take them out
      {reduced_hand, shanten, num_jokers_removed} = if Map.has_key?(state.player.tile_behavior.aliases, :any) do
        # up to 6-`shanten` any-tile jokers can be removed from hand
        # this will decrease the shanten requirement by number of jokers removed
        {any_tile_jokers, reduced_hand} = Enum.split_with(hand, &TileBehavior.is_any_joker?(&1, state.player.tile_behavior))
        {removed_jokers, jokers_to_return} = Enum.split(any_tile_jokers, max(0, 6 - shanten))
        num_jokers_removed = length(removed_jokers)
        shanten = min(6, shanten + num_jokers_removed)
        reduced_hand = reduced_hand ++ jokers_to_return
        {reduced_hand, shanten, num_jokers_removed}
      else {hand, shanten, 0} end

      shanten_definitions = Enum.drop(shanten_definitions, max(0, shanten))
      {ret, shanten} = for {i, shanten_definition} <- shanten_definitions, reduce: {nil, shanten} do
        {nil, _} when shanten >= 4 ->
          # discard disconnected tiles instead
          ret =
            Riichi.get_disconnected_tiles(reduced_hand, tile_behavior)
            |> choose_playable_tile(playables)
          ret = if ret == nil do
            Match.get_unneeded_tiles_v2(reduced_hand, calls, shanten_definition, tile_behavior)
            |> choose_playable_tile(playables)
          else ret end
          {ret, i}
        {nil, _} ->
          ret = Match.get_unneeded_tiles_v2(reduced_hand, calls, shanten_definition, tile_behavior)
          # |> IO.inspect(label: "unneeded for #{shanten}")
          |> choose_playable_tile(playables)
          # |> IO.inspect(label: "chose tile")
          {ret, i}
        ret -> ret
      end

      shanten = max(0, shanten - num_jokers_removed)
      if Debug.debug_ai() and ret != nil do
        IO.puts(" >> #{state.seat}: I'm currently #{shanten}-shanten, with #{num_jokers_removed} jokers in hand!")
      end
      if ret == nil do # shanten > 6?
        ret = Riichi.get_disconnected_tiles(hand, tile_behavior)
        |> choose_playable_tile(playables)
        {ret, :infinity}
      else {ret, shanten} end
    else {Enum.at(playables, 0), state.shanten} end
  end

  def choose_american_discard(state, playables, closest_american_hands) do
    # get shanten
    hand = Utils.strip_attrs(state.player.hand ++ state.player.draw)
    hand_length = length(hand) + length(state.player.calls |> Enum.flat_map(&Utils.call_to_tiles/1))
    joker_indices = Utils.strip_attrs(state.player.hand ++ state.player.draw)
    |> Enum.with_index()
    |> Enum.filter(fn {t, _i} -> t == :"1j" end)
    |> Enum.map(fn {_t, i} -> i end)
    shanten = closest_american_hands
    |> Enum.map(&hand_length - map_size(&1.pairing_r))
    |> Enum.min(&<=/2, fn -> :infinity end)
    # take only the best closest hands by shanten
    closest_american_hands = closest_american_hands
    |> Enum.filter(&shanten == (hand_length - map_size(&1.pairing_r)))
    # sort by difficulty
    |> Enum.sort_by(& &1.difficulty)

    if Debug.debug_ai() do
      closest_american_hands
      |> Map.new(&{&1.am_match_definition, &1.difficulty})
      |> IO.inspect(label: "#{state.seat}: #{shanten}-shanten hands")
      IO.puts("#{state.seat}: #{inspect(state.player.hand)} #{inspect(state.player.draw)}")
    end

    # rank playables by how often they appear in closest hands
    # we will discard the tile that appears the least, weighting early appearences
    # with a larger multiplier 1.5^n where the last hand is *1.5, second last is *2.25, etc
    usages = for %{pairing_r: pairing_r} <- closest_american_hands, reduce: Map.new(playables, fn {_tile, i} -> {i, 0} end) do
      usages -> usages
        |> Map.new(fn {k, v} -> {k, v * 1.5} end)
        |> Map.merge(Map.keys(pairing_r) |> Enum.frequencies(), fn _k, v1, v2 -> v1 + v2 end)
    end
    # jokers are weighted double so if the top move is a jokerless hand we might consider dropping jokers
    |> Map.new(fn {i, n} -> {i, if i in joker_indices do n * 2 else n end} end)
    # |> IO.inspect(label: "usages for #{state.seat}")

    # closest_american_hands
    # |> Enum.map(&{&1.am_match_definition, &1.pairing_r})
    # |> IO.inspect(label: "pairing_r")

    ret = playables
    # remove blind pass tiles
    |> Enum.reject(fn {tile, _i} -> Utils.strip_attrs(tile) == :"1x" end)
    # take least-useful tile, then last-most tile (usually drawn tile)
    |> Enum.min_by(fn {_tile, i} -> {usages[i], -i} end, &<=/2, fn -> nil end)
    if Debug.debug_ai() and ret != nil do
      IO.puts(" >> #{state.seat}: I'm currently #{shanten}-shanten!")
    end
    {ret, shanten}
  end

  defp choose_american_call(params, max_len) do
    %{
      player: player,
      last_discard: last_discard,
      closest_american_hands: closest_american_hands,
    } = params
    last_discard_stripped = Utils.strip_attrs(last_discard)
    last_discard_stripped = if last_discard_stripped in [:"1f", :"2f", :"3f", :"4f", :"1g", :"2g", :"3g", :"4g"] do :"1f" else last_discard_stripped end
    hand_length = length(player.hand)

    # get shanten towards all hands
    difficulties = closest_american_hands
    |> Enum.map(&{&1.difficulty, hand_length - map_size(&1.pairing_r), &1})
    |> Enum.sort(&<=/2)
    # remove all hands that are 8 difficulty more than the lowest difficulty one
    {d, _, _} = Enum.at(difficulties, 0, {100, 10000, []})
    closest_american_hands = difficulties
    |> Enum.reject(fn {d2, _, _} -> d2 > d + 8 end)
    |> Enum.map(fn {_, _, hand} -> hand end)
    only_one_hand = case closest_american_hands do [_] -> true; _ -> false end
    # threshold is 32 difficulty to start calling
    if d <= 32 or only_one_hand do
      closest_american_hands
      # since we're calling, filter for open hands only (might be none if a concealed hand is closer)
      |> Enum.reject(& &1.yaku.concealed)
      # out of those hands, see if there's any hands for which the last discard would be helpful
      # that's why we have callable_missing_tiles
      |> Enum.filter(&Utils.has_matching_tile?(&1.callable_missing_tiles, [last_discard_stripped], player.tile_behavior))
      |> then(fn x ->
        if Debug.debug_ai() and not Enum.empty?(x) do
          IO.inspect(Enum.map(x, & {&1.am_match_definition, &1.callable_missing_tiles}), label: "#{params.seat} calling #{inspect(last_discard_stripped)} for hands")
        end
        x
      end)
      # check each hand to see if it's a pung, kong, quint, or sextet
      |> Enum.flat_map(fn hand -> hand.arranged_hand
        |> Utils.strip_attrs()
        |> Enum.chunk_by(&:"3x" == &1)
        |> Enum.reject(&:"3x" in &1)
        |> Enum.filter(&last_discard_stripped in &1)
        |> Enum.map(&length(&1))
      end)
      # filter for max_len
      |> Enum.filter(& &1 <= max_len)
      # take max, or return nil if empty
      |> Enum.max(&>=/2, fn -> nil end)
    else nil end
  end

  defp get_mark_choices(source, players, revealed_tiles, scryed_tiles) do
    if source in Marking.special_keys() do
      []
    else
      case source do
        :hand          -> Enum.flat_map(players, fn {seat, p} -> Enum.map(p.hand ++ p.draw, &{seat, source, &1}) |> Enum.with_index() end)
        :calls         -> Enum.flat_map(players, fn {seat, p} -> Enum.map(p.calls, &{seat, source, &1}) |> Enum.with_index() end)
        :discard       -> Enum.flat_map(players, fn {seat, p} -> Enum.map(p.pond, &{seat, source, &1}) |> Enum.with_index() end)
        :aside         -> Enum.flat_map(players, fn {seat, p} -> Enum.map(p.aside, &{seat, source, &1}) |> Enum.with_index() end)
        :revealed_tile -> revealed_tiles |> Enum.map(&{nil, source, &1}) |> Enum.with_index()
        :scry          -> scryed_tiles |> Enum.map(&{nil, source, &1}) |> Enum.with_index()
        _              ->
          IO.puts("AI does not recognize the mark source #{inspect(source)}")
          {nil, nil, nil}
      end
    end
  end

  defp get_minefield_discard_danger(minefield_tiles, waits, doras, visible_tiles, tile, tile_behavior) do
    # really dumb heuristic for now
    genbutsu = Utils.strip_attrs(visible_tiles -- minefield_tiles)
    suji = Riichi.genbutsu_to_suji(genbutsu, tile_behavior)
    hidden_count = Utils.inverse_frequencies(visible_tiles, tile_behavior)
    |> Map.get(tile, 0)
    centralness = Riichi.get_centralness(tile)
    # true & higher numbers = don't discard
    {tile not in genbutsu, tile in waits, tile not in suji, tile in doras, hidden_count, centralness}
  end

  def handle_info(:initialize, state) do
    state = state
    |> Map.put(:initialized, true)
    |> Map.put(:shanten, -1) # make it try all the shanten definitions again
    |> Map.put(:preselected_flower, nil)
    |> Map.put(:minefield_tiles, nil)
    |> Map.put(:minefield_hand, nil)
    |> Map.put(:minefield_waits, nil)
    |> Map.put(:amerijong_timeout, 0)

    ai_speed = Rules.get(state.rules_ref, "ai_speed", @ai_speed)
    ai_speed = if ai_speed > 0 and ai_speed <= 32 do ai_speed else @ai_speed end
    state = Map.put(state, :ai_speed, ai_speed)

    # chinitsu needs match definitions so we don't chombo
    state = if state.ruleset == "chinitsu" do
      win = Rules.translate_match_definitions(state.rules_ref, "win", true)
      win = if win == nil or win == [] do [] else win end
      state = Map.put(state, :win_defn, win)
      state
    else state end

    GenServer.cast(state.game_state, :notify_ai)
    {:noreply, state}
  end
  
  def handle_info({:your_turn, params}, state) do
    t = System.os_time(:millisecond)
    %{
      player: player,
      visible_tiles: visible_tiles,
      closest_american_hands: closest_american_hands
    } = params
    if state.initialized do
      state = Map.put(state, :player, player)
      if GenServer.call(state.game_state, {:can_discard, state.seat}, :infinity) do
        state = Map.put(state, :player, player)
        playables = get_playables(state, params, fn tile -> GenServer.call(state.game_state, {:is_playable, state.seat, tile}, :infinity) end)

        if not Enum.empty?(playables) do
          # pick a random tile
          # {_tile, index} = Enum.random(playables)
          # pick the first playable tile
          # {_tile, index} = Enum.at(playables, 0)
          # pick the last playable tile (the draw)
          # {_tile, index} = Enum.at(playables, -1)
          # use our rudimentary AI for discarding
          if Debug.debug_ai() do
            IO.puts(" >> #{state.seat}: Hand: #{inspect(Utils.sort_tiles(player.hand ++ player.draw))}")
          end
          GenServer.cast(state.game_state, {:ai_thinking, state.seat})
          {{tile, index}, shanten} = cond do
            state.tsumogiri_bot -> {Enum.at(playables, -1), :infinity} # tsumogiri
            state.ruleset == "american" ->
              if Enum.empty?(params.closest_american_hands) do
                :timer.apply_after(100, GenServer, :cast, [state.game_state, :notify_ai])
                {{nil, -1}, :infinity}
              else
                case choose_american_discard(state, playables, closest_american_hands) do
                  {nil, _} ->
                    if Debug.debug_ai() do
                      IO.puts(" >> #{state.seat}: Couldn't find a tile to discard! Doing tsumogiri instead")
                    end
                    {Enum.at(playables, -1), :infinity} # tsumogiri, or last playable tile
                  t -> t
                end
              end
            true ->
              case choose_discard(state, playables, visible_tiles) do
                {nil, _} ->
                  if Debug.debug_ai() do
                    IO.puts(" >> #{state.seat}: Couldn't find a tile to discard! Doing tsumogiri instead")
                  end
                  {Enum.at(playables, -1), :infinity} # tsumogiri, or last playable tile
                t -> t
              end
          end
          {state, {tile, index}, shanten} = if tile == nil do
            state = Map.update(state, :amerijong_timeout, 1, & &1 + 1)
            if state.amerijong_timeout >= 3 do
              # we tried 3 times to generate nearest hands and got empty every time
              # just tsumogiri or last playable
              if Debug.debug_ai() do
                IO.puts(" >> #{state.seat}: Failed to find closest american hands, resorting to tsumogiri")
              end
              {state, Enum.at(playables, -1), :infinity}
            else {state, {tile, index}, shanten} end
          else {state, {tile, index}, shanten} end

          state = Map.put(state, :shanten, shanten)
          if Debug.debug_ai() do
            IO.puts(" >> #{state.seat}: It's my turn to play a tile! #{inspect(playables)} / chose: #{inspect(tile)}")
          end
          elapsed_time = System.os_time(:millisecond) - t
          wait_time = trunc(1200 / Map.get(state, :ai_speed, @ai_speed))
          if elapsed_time < wait_time do
            Process.sleep(wait_time - elapsed_time)
          else
            if Debug.debug_ai() do
              IO.puts(" >> #{state.seat}: Took #{System.os_time(:millisecond) - t} ms to come to a decision")
            end
          end

          state = if tile != nil do
            # if we're about to discard a joker/flower, call it instead
            tile = Utils.strip_attrs(tile)
            button_name = cond do
              "flower" in player.buttons -> "flower"
              "joker" in player.buttons -> "joker"
              true -> nil
            end
            choice = if button_name != nil do
              {:call, choices} = player.button_choices[button_name]
              Enum.find(choices[nil], fn [choice] -> Utils.same_tile(choice, tile) end)
            else nil end
            state = if choice != nil do
              GenServer.cast(state.game_state, {:press_button, state.seat, button_name})
              Map.put(state, :preselected_flower, tile)
            else
              GenServer.cast(state.game_state, {:play_tile, state.seat, index})
              state
            end
            state = Map.put(state, :amerijong_timeout, 0)
            state
          else state end
          {:noreply, state}
        else
          if Debug.debug_ai() do
            IO.puts(" >> #{state.seat}: It's my turn to play a tile, but there are no tiles I can play")
          end
          {:noreply, state}
        end
      else
        if Debug.debug_ai() do
          IO.puts(" >> #{state.seat}: You said it's my turn to play a tile, but I am not in a state in which I can discard")
        end
        {:noreply, state}
      end
    else
      # reschedule this for after we initialize
      :timer.apply_after(1000, Kernel, :send, [self(), {:your_turn, params}])
      {:noreply, state}
    end
  end

  @slow_buttons ["chii", "pon", "daiminkan", "ron", "hu", "mahjong_discard", "mahjong_draw", "4_am_sextet", "3_am_quint", "2_am_kong", "1_am_pung"]
  def handle_info({:buttons, params}, state) do
    t = System.os_time(:millisecond)
    %{
      player: player,
      turn: turn,
      last_discard: last_discard,
      last_discarder_status: last_discarder_status,
      last_called_tile: last_called_tile,
    } = params
    if state.initialized do
      state = Map.put(state, :player, player)
      # pick a random button
      # button_name = Enum.random(player.buttons)
      # pick the first button
      # button_name = Enum.at(player.buttons, 0)
      # pick the last button
      # button_name = Enum.at(player.buttons, -1)

      # TODO clear thinking upon pressing a button
      # GenServer.cast(state.game_state, {:ai_thinking, state.seat})
      button_name = cond do
        state.tsumogiri_bot -> cond do
          "skip" in player.buttons -> "skip"
          "anfuun" in player.buttons -> "anfuun"
          "flower" in player.buttons -> "flower"
          "start_flower" in player.buttons -> "start_flower"
          "start_no_flower" in player.buttons -> "start_no_flower"
          "extra_turn" in player.buttons -> "extra_turn"
          "start_pass" in player.buttons -> "start_pass"
          true -> Enum.random(player.buttons)
        end
        "void_manzu" in player.buttons ->
          # count suits, pick the minimum suit
          hand = player.hand ++ player.draw
          num_manzu = hand |> Enum.filter(&Riichi.is_manzu?/1) |> length()
          num_pinzu = hand |> Enum.filter(&Riichi.is_pinzu?/1) |> length()
          num_souzu = hand |> Enum.filter(&Riichi.is_souzu?/1) |> length()
          num_stars = if "void_stars" in player.buttons do hand |> Enum.filter(&Riichi.is_star?/1) |> length() else :infinity end
          minimum = min(num_manzu, num_pinzu) |> min(num_souzu) |> min(num_stars)
          cond do
            num_manzu == minimum -> "void_manzu"
            num_pinzu == minimum -> "void_pinzu"
            num_souzu == minimum -> "void_souzu"
            num_stars == minimum -> "void_stars"
          end
        state.ruleset == "american" ->
          cond do
            "continue_charleston" in player.buttons ->
              hand_length = length(player.hand)
              best_shanten = params.closest_american_hands
              |> Enum.map(&hand_length - map_size(&1.pairing_r))
              |> Enum.min()
              if best_shanten <= 4 do "skip_charleston" else "continue_charleston" end
            "mahjong_discard" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "mahjong_discard"
            "mahjong_draw" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.win, player.tile_behavior) -> "mahjong_draw"
            "am_joker_swap" in player.buttons -> "am_joker_swap"
            "am_blank_swap" in player.buttons -> "am_blank_swap"
            true ->
              if Enum.empty?(params.closest_american_hands) do
                :timer.apply_after(1000, GenServer, :cast, [state.game_state, :notify_ai])
                cond do
                  "skip" in player.buttons -> "skip"
                  true -> Enum.random(player.buttons)
                end
              else
                cond do
                  "4_am_sextet" in player.buttons -> case choose_american_call(params, 6) do
                    6 -> "4_am_sextet"
                    5 -> "3_am_quint"
                    4 -> "2_am_kong"
                    3 -> "1_am_pung"
                    _ -> "skip"
                  end
                  "3_am_quint" in player.buttons -> case choose_american_call(params, 5) do
                    5 -> "3_am_quint"
                    4 -> "2_am_kong"
                    3 -> "1_am_pung"
                    _ -> "skip"
                  end
                  "2_am_kong" in player.buttons -> case choose_american_call(params, 4) do
                    4 -> "2_am_kong"
                    3 -> "1_am_pung"
                    _ -> "skip"
                  end
                  "1_am_pung" in player.buttons -> case choose_american_call(params, 3) do
                    3 -> "1_am_pung"
                    _ -> "skip"
                  end
                  "skip" in player.buttons -> "skip"
                  true -> Enum.random(player.buttons)
                end
              end
          end
        state.ruleset == "chinitsu" ->
          cond do
            "ron" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.win_defn, player.tile_behavior) -> "ron"
            "tsumo" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.win_defn, player.tile_behavior) -> "tsumo"
            "riichi" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.tenpai_defn, player.tile_behavior) and length(Enum.uniq(Utils.strip_attrs(player.hand ++ player.draw))) >= 7 -> "riichi"
            "ankan" in player.buttons -> "ankan"
            true -> "skip"
          end
        state.ruleset in ["fuzhou", "vietnamese", "filipino", "shenyang"] ->
          cond do
            "ron" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "ron"
            "tsumo" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.win, player.tile_behavior) -> "tsumo"
            "flower" in player.buttons -> "flower"
            "start_flower" in player.buttons -> "start_flower"
            "start_no_flower" in player.buttons -> "start_no_flower"
            "dragons" in player.buttons -> "dragons"
            "winds" in player.buttons -> "winds"
            "beauty" in player.buttons -> "beauty"
            "beauty_self" in player.buttons -> "beauty_self"
            "news" in player.buttons -> "news"
            "news_self" in player.buttons -> "news_self"
            "daiminkan" in player.buttons -> "daiminkan"
            "ankan" in player.buttons -> "ankan"
            "kakan" in player.buttons -> "kakan"
            "pon" in player.buttons -> "pon"
            "chii" in player.buttons -> "chii"
            true -> Enum.random(player.buttons)
          end
        state.ruleset == "bloody30faan" ->
          cond do
            "ron" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "ron"
            "chankan" in player.buttons and Match.match_hand(player.hand ++ [last_called_tile], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "chankan"
            "tsumo" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.win, player.tile_behavior) -> "tsumo"
            "ankan" in player.buttons -> "ankan"
            true -> "skip"
          end
        "ron" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "ron"
        "chankan" in player.buttons and Match.match_hand(player.hand ++ [last_called_tile], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "chankan"
        "tsumo" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.win, player.tile_behavior) -> "tsumo"
        "hu" in player.buttons and Match.match_hand(player.hand ++ [last_discard], player.calls, state.shanten_definitions.win, player.tile_behavior) -> "hu"
        "zimo" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.win, player.tile_behavior) -> "zimo"
        "riichi" in player.buttons and Match.match_hand(player.hand ++ player.draw, player.calls, state.shanten_definitions.tenpai, player.tile_behavior) -> "riichi"
        "flower_tsumo" in player.buttons -> "flower_tsumo"
        "flower_chankan" in player.buttons -> "flower_chankan"
        "flower_ron" in player.buttons -> "flower_ron"
        "annobekan" in player.buttons -> "annobekan"
        "grand_cross" in player.buttons -> "grand_cross"
        # "beauty" in player.buttons -> "beauty"
        "beauty_self" in player.buttons -> "beauty_self"
        # "news" in player.buttons -> "news"
        "news_self" in player.buttons -> "news_self"
        "dragons" in player.buttons -> "dragons"
        "winds" in player.buttons -> "winds"
        "ankan" in player.buttons -> "ankan"
        # "kakan" in player.buttons -> "kakan"
        # "daiminkan" in player.buttons -> "daiminkan"
        # "pon" in player.buttons -> "pon"
        # "chii" in player.buttons -> "chii"
        "anfuun" in player.buttons -> "anfuun"
        "joker_swap" in player.buttons -> "joker_swap"
        "flower" in player.buttons -> "flower"
        "nukidora" in player.buttons -> "nukidora"
        "start_flower" in player.buttons -> "start_flower"
        "start_no_flower" in player.buttons -> "start_no_flower"
        "extra_turn" in player.buttons -> "extra_turn"
        "reveal" in player.buttons -> if "riichi" in last_discarder_status do "reveal" else "reveal_skip" end
        "lock_skip" in player.buttons -> "lock_skip"
        "last_tile_draw" in player.buttons -> "last_tile_draw"
        "skip" in player.buttons and state.seat != turn -> "skip"
        true -> Enum.random(player.buttons -- ["kyuushu_kyuuhai"])
      end
      if Debug.debug_ai() do
        IO.puts(" >> #{state.seat}: It's my turn to press buttons! #{inspect(player.buttons)} / chose: #{button_name}")
      end
      elapsed_time = System.os_time(:millisecond) - t
      wait_time = if button_name in @slow_buttons do
        trunc(1200 / Map.get(state, :ai_speed, @ai_speed))
      else
        trunc(120 / Map.get(state, :ai_speed, @ai_speed))
      end
      if button_name != "skip" do
        if elapsed_time < wait_time do
          Process.sleep(wait_time - elapsed_time)
        else
          if Debug.debug_ai() do
            IO.puts(" >> #{state.seat}: Took #{System.os_time(:millisecond) - t} ms to come to a decision")
          end
        end
      end
      if button_name == "skip" and state.seat == turn and Enum.empty?(player.deferred_context_actions) do
        GenServer.cast(state.game_state, {:ai_ignore_buttons, state.seat})
      else
        GenServer.cast(state.game_state, {:press_button, state.seat, button_name})
      end
      state = Map.put(state, :preselected_flower, nil)
      {:noreply, state}
    else
      # reschedule this for after we initialize
      :timer.apply_after(1000, Kernel, :send, [self(), {:buttons, params}])
      {:noreply, state}
    end
  end

  def handle_info({:call_buttons, %{player: player}}, state) do
    if state.initialized do
      state = Map.put(state, :player, player)
      {called_tile, call_choice} = case state.ruleset do
        "american" ->
          # pick the option using the least jokers
          {called_tile, call_choices} = Enum.at(player.call_buttons, 0)
          call_choice = Enum.min_by(call_choices, fn call_choice -> Enum.count(Utils.strip_attrs(call_choice), & &1 == :"1j") end)
          {called_tile, call_choice}
        _ ->
          # pick a random call
          called_tile = player.call_buttons
          |> Map.keys()
          |> Enum.filter(fn tile -> not Enum.empty?(player.call_buttons[tile]) end)
          |> Enum.random()
          cond do
            called_tile == "saki" -> {"saki", nil}
            state.preselected_flower != nil -> {nil, [state.preselected_flower]}
            true -> {called_tile, Enum.random(player.call_buttons[called_tile])}
          end
      end
      if called_tile != "saki" do
        if Debug.debug_ai() do
          IO.puts(" >> #{state.seat}: It's my turn to press call buttons! #{inspect(player.call_buttons)} / chose: #{inspect(called_tile)} #{inspect(call_choice)}")
        end
        Process.sleep(trunc(500 / Map.get(state, :ai_speed, @ai_speed)))
        GenServer.cast(state.game_state, {:press_call_button, state.seat, call_choice, called_tile})
      else
        [choice] = Enum.random(player.call_buttons["saki"])
        if Debug.debug_ai() do
          IO.puts(" >> #{state.seat}: It's my turn to choose a saki card! #{inspect(player.call_buttons)} / chose: #{inspect(choice)}")
        end
        Process.sleep(trunc(500 / Map.get(state, :ai_speed, @ai_speed)))
        GenServer.cast(state.game_state, {:press_saki_card, state.seat, choice})
      end
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_info({:set_best_minefield_hand, minefield_tiles, minefield_hand}, state) do
    minefield_waits = Match.get_waits(minefield_hand, [], state.shanten_definitions.win, state.player.tile_behavior)
    state = state
    |> Map.put(:minefield_tiles, minefield_tiles)
    |> Map.put(:minefield_hand, minefield_hand)
    |> Map.put(:minefield_waits, minefield_waits)
    {:noreply, state}
  end

  def handle_info({:mark_tiles, %{player: player, players: players, visible_tiles: visible_tiles, revealed_tiles: revealed_tiles, scryed_tiles: scryed_tiles, doras: doras, marked_objects: marked_objects, closest_american_hands: closest_american_hands}}, state) do
    if state.initialized do
      state = Map.put(state, :player, player)
      if Debug.debug_ai() do
        IO.puts(" >> #{state.seat}: It's my turn to mark tiles!")
      end
      # for each source, generate all possible choices and pick one of them
      Process.sleep(trunc(500 / Map.get(state, :ai_speed, @ai_speed))) 
      choices = marked_objects
      |> Enum.reject(fn {source, mark_info} -> source in Marking.special_keys() or (mark_info != nil and length(mark_info.marked) >= mark_info.needed) end)
      |> Enum.flat_map(fn {source, _mark_info} -> get_mark_choices(source, players, revealed_tiles, scryed_tiles) end)
      |> Enum.filter(fn {{seat, source, _obj}, i} -> GenServer.call(state.game_state, {:can_mark?, state.seat, seat, i, source}, :infinity) end)
      |> Enum.shuffle()

      has_minefield_hand = if length(player.hand) == 34 do
        Utils.strip_attrs(Map.get(state, :minefield_tiles, [])) == Utils.strip_attrs(player.hand)
      else Map.has_key?(state, :minefield_hand) end
      {state, choices} = case state.ruleset do
        "minefield" ->
          cond do
            Marking.is_marking?(marked_objects, :hand) ->
              # marking stage
              if has_minefield_hand do
                remaining_tiles = state.minefield_hand -- Enum.map(Marking.get_marked(marked_objects, :hand), fn {tile, _seat, _ix} -> tile end)
                {state, Enum.filter(choices, fn {{_seat, _source, tile}, _i} -> Utils.has_matching_tile?([tile], remaining_tiles) end)}
              else
                GenServer.cast(state.game_state, {:ai_thinking, state.seat})
                GenServer.cast(state.game_state, {:get_best_minefield_hand, state.seat, state.shanten_definitions.tenpai})
                {state, []}
              end
            Marking.is_marking?(marked_objects, :aside) ->
              # discard stage
              choice = Enum.min_by(choices, fn {{_seat, _source, tile}, _i} -> get_minefield_discard_danger(state.minefield_tiles, state.minefield_waits, doras, visible_tiles, tile, player.tile_behavior) end, &<=/2, fn -> nil end)
              {state, if choice == nil do [] else [choice] end}
            true -> {state, []}
          end
        "american" ->
          if Marking.is_marking?(marked_objects, :calls) do
            # we're swapping out a joker
            # check if any of our choices is a call
            if Enum.any?(choices, fn {{_seat, source, _obj}, _i} -> source == :calls end) do
              # select the call first
              {state, Enum.filter(choices, fn {{_seat, source, _obj}, _i} -> source == :calls end)}
            else
              # if we selected a call already, select the first valid tile
              {state, choices}
            end
          else
            # otherwise, we're selecting for charleston
            playables = Enum.map(choices, fn {{_seat, _source, obj}, i} -> {obj, i} end)
            case choose_american_discard(state, playables, closest_american_hands) do
              {nil, _} -> {state, []}
              {{_, i}, _} -> {state, Enum.filter(choices, fn {_, j} -> i == j end)}
            end
          end
        "chinitsu" ->
          if Marking.is_marking?(marked_objects, :hand) do
            playables = Enum.map(choices, fn {{_seat, _source, obj}, i} -> {obj, i} end)
            {{_, i}, _} = choose_discard(state, playables, visible_tiles)
            # IO.inspect({choices, i, Enum.filter(choices, fn {_, j} -> i == j end)})
            {state, Enum.filter(choices, fn {_, j} -> i == j end)}
          else {state, choices} end
        _ -> {state, choices}
      end

      if state.ruleset != "minefield" or has_minefield_hand do
        case choices do
          [{{seat, source, _obj}, i} | _] ->
            # if Debug.debug_ai() do
            #   IO.puts(" >> #{state.seat}: Marking tile #{i}")
            # end
            GenServer.cast(state.game_state, {:mark_tile, state.seat, seat, i, source})
            GenServer.cast(state.game_state, {:confirm_marked_objects, state.seat})
          _ ->
            if Marking.marked_enough_objects?(marked_objects) do
              GenServer.cast(state.game_state, {:confirm_marked_objects, state.seat})
            else
              if Debug.debug_ai() do
                IO.puts(" >> #{state.seat}: Unfortunately I cannot mark anything")
                IO.puts(" >> #{state.seat}: My choices were: #{inspect(choices)}")
                IO.puts(" >> #{state.seat}: My marking state was: #{inspect(marked_objects)}")
                IO.puts(" >> #{state.seat}: My playable indices were: #{inspect(state.player.cache.playable_indices)}")
                if state.ruleset == "minefield" do
                  IO.puts(" >> #{state.seat}: My minefield hand was: #{inspect(state.minefield_hand)}")
                end
              end
              GenServer.cast(state.game_state, {:clear_marked_objects, state.seat})
            end
        end
      end
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  def handle_info({:declare_yaku, %{player: player}}, state) do
    if state.initialized do
      state = %{ state | player: player }
      if Debug.debug_ai() do
        IO.puts(" >> #{state.seat}: It's my turn to declare yaku!")
      end
      GenServer.cast(state.game_state, {:declare_yaku, state.seat, ["Riichi"]})
      {:noreply, state}
    else
      {:noreply, state}
    end
  end
end