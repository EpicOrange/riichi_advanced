defmodule RiichiAdvanced.GameState.American do
  alias RiichiAdvanced.GameState.Buttons, as: Buttons
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.GameState.Rules, as: Rules
  alias RiichiAdvanced.Match, as: Match
  alias RiichiAdvanced.MatchOld, as: MatchOld
  alias RiichiAdvanced.Utils, as: Utils
  import RiichiAdvanced.GameState
  use Nebulex.Caching

  @jokers [:"0j", :"1j", :"2j", :"3j", :"4j", :"5j", :"6j", :"7j", :"8j", :any]

  # each american match definition is a string, like
  # "FF 3333a 6666b 9999c"
  # translated to match definitions this becomes something like
  # [
  #   [[[[["3m","3m","3m","3m"]], 1], [[["6p","6p","6p","6p"]], 1], [[["9s","9s","9s","9s"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]],
  #   [[[[["3m","3m","3m","3m"]], 1], [[["6s","6s","6s","6s"]], 1], [[["9p","9p","9p","9p"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]],
  #   [[[[["3p","3p","3p","3p"]], 1], [[["6m","6m","6m","6m"]], 1], [[["9s","9s","9s","9s"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]],
  #   [[[[["3p","3p","3p","3p"]], 1], [[["6s","6s","6s","6s"]], 1], [[["9m","9m","9m","9m"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]],
  #   [[[[["3s","3s","3s","3s"]], 1], [[["6m","6m","6m","6m"]], 1], [[["9p","9p","9p","9p"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]],
  #   [[[[["3s","3s","3s","3s"]], 1], [[["6p","6p","6p","6p"]], 1], [[["9m","9m","9m","9m"]], 1], "nojoker", ["1f","2f","3f","4f","1g","2g","3g","4g"], 2]]
  # ]
  defp preprocess_american_match_definition(am_match_definition) do
    # e.g. "FF 2024a 2222b 2222c" becomes
    # [
    #   [{:unsuited, [["1f", "2f", "3f", "4f", "1g", "2g", "3g", "4g"], 2]}],
    #   [{:a, ["2", "0", "2", "4"]}],
    #   [{:b, ["2", "2", "2", "2"]}],
    #   [{:c, ["2", "2", "2", "2"]}]
    # ]
    # each group is a list of alternatives, like "22a|33a"
    # becomes [{:a, ["2", "2"]}, {:b, ["3", "3"]}]
    for group <- String.split(am_match_definition), reduce: [[]] do
      results ->
        for result <- results, group <- String.split(group, "|") do
          t = String.first(group)
          cond do
            # unsuited groups include F (flowers), Z (winds), 0 (5z), and any wind group (NNN, NEWS, EW, etc)
            # the rest (1-9, D (dragons), X (relative)) are suited, requiring "a" "b" or "c" as a suffix
            # also D (dragons) without a suffix is considered an any-suit dragon
            t in ["F", "0", "G", "R", "N", "E", "W", "S", "J"] ->
              # unsuited group
              groups = for {c, freq} <- group |> String.graphemes() |> Enum.frequencies() do
                case c do
                  "F" -> [[["1f","2f","3f","4f","1g","2g","3g","4g"], freq]]
                  # below we use List.duplicate so that they can match calls
                  "0" -> [[[List.duplicate("0z", freq)], 1]]
                  "G" -> [[[List.duplicate("6z", freq)], 1]]
                  "R" -> [[[List.duplicate("7z", freq)], 1]]
                  "N" -> [[[List.duplicate("4z", freq)], 1]]
                  "E" -> [[[List.duplicate("1z", freq)], 1]]
                  "W" -> [[[List.duplicate("3z", freq)], 1]]
                  "S" -> [[[List.duplicate("2z", freq)], 1]]
                  "J" -> [[[List.duplicate("1j", freq)], 1]]
                  # note: the hopcroft-karp matcher might greedily fill AAAA before other things
                  # until that's dealt with, AAA, AAAm, AAAAp (and such) will not work well
                  # "A" -> case String.last(group) do
                  #     "m" -> [[Enum.map(["1m","2m","3m","4m","5m","6m","7m","8m","9m"], &List.duplicate(&1, freq)), 1]]
                  #     "p" -> [[Enum.map(["1p","2p","3p","4p","5p","6p","7p","8p","9p"], &List.duplicate(&1, freq)), 1]]
                  #     "s" -> [[Enum.map(["1s","2s","3s","4s","5s","6s","7s","8s","9s"], &List.duplicate(&1, freq)), 1]]
                  #     "w" -> [[Enum.map(["1z","2z","3z","4z"], &List.duplicate(&1, freq)), 1]]
                  #     "d" -> [[Enum.map(["0z","6z","7z"], &List.duplicate(&1, freq)), 1]]
                  #     "z" -> [[Enum.map(["1z","2z","3z","4z","0z","6z","7z"], &List.duplicate(&1, freq)), 1]]
                  #     _   -> [[Enum.map(["1m","2m","3m","4m","5m","6m","7m","8m","9m","1p","2p","3p","4p","5p","6p","7p","8p","9p","1s","2s","3s","4s","5s","6s","7s","8s","9s","1z","2z","3z","4z","0z","6z","7z","1f","1j"], &List.duplicate(&1, freq)), 1]]
                  #   end
                  _   -> 
                    IO.inspect("Unknown character #{inspect(c)} in unsuited group #{inspect(group)}")
                    []
                end
              end |> Enum.concat()
              result ++ Enum.map(groups, &{:unsuited, &1})
            t in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "D", "Z"] ->
              suit = case String.last(group) do
                "a" -> :a
                "b" -> :b
                "c" -> :c
                _   -> nil
              end
              if suit == nil do
                freq = String.length(group)
                tiles = case t do
                  "D" -> [List.duplicate("0z", freq), List.duplicate("6z", freq), List.duplicate("7z", freq)]
                  "Z" -> [List.duplicate("1z", freq), List.duplicate("2z", freq), List.duplicate("3z", freq), List.duplicate("4z", freq)]
                  _   -> case String.last(group) do
                    "m" -> [List.duplicate(t <> "m", freq)]
                    "p" -> [List.duplicate(t <> "p", freq)]
                    "s" -> [List.duplicate(t <> "s", freq)]
                    _   -> [List.duplicate(t <> "m", freq), List.duplicate(t <> "p", freq), List.duplicate(t <> "s", freq)]
                  end
                end
                result ++ [{:unsuited, [tiles, 1]}]
              else
                tiles = group |> String.graphemes() |> Enum.drop(-1)
                result ++ [{suit, tiles}]
              end
            t == "X" ->
              suit = case String.last(group) do
                "a" -> :a
                "b" -> :b
                "c" -> :c
                _   -> nil
              end
              if suit == nil do
                num = group |> String.graphemes() |> Enum.drop(-1) |> length()
                shift = String.last(group) |> String.to_integer()
                result ++ [{:unsuited, [[List.duplicate(shift, num)], 1]}]
              else
                num = group |> String.graphemes() |> Enum.drop(-2) |> length()
                shift = String.slice(group, -2, 1) |> String.to_integer()
                result ++ [{suit, List.duplicate(shift, num)}]
              end
            true ->
              IO.puts("Invalid american match spec letter #{t} in #{am_match_definition}")
              nil
          end
        end
    end
  end
  defp translate_american_match_definitions_suits(groups, suit) do
    if suit != nil do
      for group <- groups do
        Enum.map(group, fn tile ->
          cond do
            is_integer(tile) and suit == "A" -> tile + 0
            is_integer(tile) and suit == "B" -> tile + 10
            is_integer(tile) and suit == "C" -> tile + 20
            tile == "D" -> "D" <> suit
            tile == "R" -> "7z"
            tile == "G" -> "6z"
            tile == "0" -> "0z"
            true -> tile <> suit
          end
        end)
      end
    else [] end
  end

  defp translate_american_match_definitions_postprocess({am_match_definition, match_definition}) do
    # move all single-tile, mixed-tile, and pair groups to the end, separated by a "nojoker" tag
    {use_jokers, nojokers} = Enum.split_with(match_definition, fn [groups, num] ->
      num_tiles = cond do
        is_list(groups) and Enum.all?(groups, &is_list(&1) or &1 in MatchOld.group_keywords()) ->
          groups
          |> Enum.reject(& &1 in MatchOld.group_keywords())
          |> Enum.map(&cond do
            Enum.all?(&1, fn subgroup -> is_list(subgroup) end) -> length(Enum.at(&1, 0))
            Enum.all?(&1, fn tile -> tile == Enum.at(&1, 0) end) -> length(&1)
            true -> 1
          end)
          |> Enum.max()
        true -> num
      end
      num_tiles >= 3
    end)

    nojokers = if Enum.empty?(nojokers) do [] else ["nojoker"] ++ nojokers end

    # add "nojoker" for unique groups as well
    use_jokers = Enum.map(use_jokers, fn [groups, num] ->
      cond do
        is_list(groups) and "unique" in groups ->
          {keywords, groups} = Enum.split_with(groups, & &1 in MatchOld.group_keywords())
          {jokers, nojokers} = if groups == ["1f", "2f", "3f", "4f", "1g", "2g", "3g", "4g"] do
            # flowers are treated specially
            if num >= 3 do {groups, []} else {[], groups} end
          else
            {jokers, nojokers} = Enum.split_with(Enum.frequencies(groups), fn {_tile, freq} -> freq >= 3 end)
            jokers = Enum.flat_map(Enum.sort(jokers), fn {tile, freq} -> List.duplicate(tile, freq) end)
            nojokers = if Enum.empty?(nojokers) do [] else ["nojoker"] ++ Enum.flat_map(Enum.sort(nojokers), fn {tile, freq} -> List.duplicate(tile, freq) end) end
            {jokers, nojokers}
          end
          [keywords ++ jokers ++ nojokers, num]
        true -> [groups, num]
      end
    end)
    # note: do NOT add "exhaustive" (game will refuse to start)
    ret = ["dismantle_calls"] ++ use_jokers ++ nojokers
    if am_match_definition in Debug.debug_am_match_definitions() do
      ["debug"] ++ ret
    else ret end
  end

  def is_american_match_definition?(match_definition) do
    is_binary(match_definition) and (String.contains?(match_definition, " ") or String.contains?(match_definition, "|"))
  end

  @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:translate_american_match_definitions, am_match_definitions}, opts: [ttl: :timer.seconds(10)])
  def translate_american_match_definitions(am_match_definitions) do
    for am_match_definition <- List.wrap(am_match_definitions) do
      # e.g. "FF 2024a 2222b 2222c" becomes
      # %{
      #   unsuited: [[["1f", "2f", "3f", "4f", "1g", "2g", "3g", "4g"], 2]],
      #   a: [["2", "0", "2", "4"]],
      #   b: [["2", "2", "2", "2"]],
      #   c: [["2", "2", "2", "2"]]
      # }
      parsed = am_match_definition
      |> preprocess_american_match_definition()
      |> Enum.flat_map(fn groups ->
        for {suit, group} <- groups, reduce: [%{unsuited: [], a: [], b: [], c: []}] do
          parsed -> for acc <- parsed, do: Map.update!(acc, suit, & &1 ++ [group])
        end
      end)
      for choice <- parsed, [sa, sb, sc] <- [["A","B","C"], ["A","C","B"]] do
        parsed_groups =
          translate_american_match_definitions_suits(choice.a, sa)
          ++ translate_american_match_definitions_suits(choice.b, sb)
          ++ translate_american_match_definitions_suits(choice.c, sc)
        {offsets, nonoffsets} = Enum.split_with(parsed_groups, &Enum.any?(&1, fn t -> MatchOld.is_offset(t) end))
        # optimally we combine all offsets together
        # but for size 1-2 groups whose member(s) are repeated in another group,
        # we want to keep them separate, so they can be marked nojoker later
        offsets_i = offsets
        |> Enum.reject(&Enum.empty?/1)
        |> Enum.with_index()
        {offsets, nojoker_offsets} = offsets_i
        |> Enum.split_with(fn {group, i} ->
          length(group) >= 3 or not Enum.any?(Enum.drop(offsets, i+1), fn os -> Enum.any?(group, & &1 in os) end)
        end)
        offsets = Enum.map(offsets, fn {g, _i} -> g end)
        nojoker_offsets = Enum.map(nojoker_offsets, fn {g, _i} -> g end)
        offsets = if Enum.empty?(offsets) do
          nojoker_offsets
        else
          [Enum.concat(offsets) | nojoker_offsets]
        end
        |> Enum.map(fn g -> [["unique" | g], length(g)] end)
        nonoffsets = Enum.map(nonoffsets, fn g -> [[g], 1] end)
        [offsets ++ nonoffsets ++ choice.unsuited]
      end
      |> Enum.concat()
      |> Enum.map(&{am_match_definition, &1})
    end
    |> Enum.concat()
    |> Enum.uniq()
    |> Enum.map(&translate_american_match_definitions_postprocess/1)
  end
  defp translate_letter_to_tile_spec(letter, suit) do
    offsets = %{"A" => 0, "B" => 10, "C" => 20}
    case letter do
      "0" -> "0z"
      _ when is_integer(letter) -> rem(letter + offsets[suit], 30)
      _   -> letter <> suit
    end
  end
  # ["2m", "0z", "2m", "4m"], [:"2m", :"1j", :"4m", :"0z"] => [:"2m", :"0z", :"1j", :"4m"]
  def arrange_american_group(group, tiles, tile_behavior, acc \\ [])
  def arrange_american_group([], tiles, _tile_behavior, acc), do: Enum.reverse(acc) ++ tiles
  def arrange_american_group([tile_spec | group], tiles, tile_behavior, acc) do
    tile = Utils.to_tile(tile_spec)
    case Enum.find_index(tiles, &Utils.same_tile(&1, tile, tile_behavior)) do
      nil -> tiles
      ix  -> arrange_american_group(group, List.delete_at(tiles, ix), tile_behavior, [Enum.at(tiles, ix) | acc])
    end
  end
  def arrange_american_hand(am_match_definitions, hand, calls, tile_behavior) do
    call_tiles = Enum.map(calls, &Utils.call_to_tiles/1)
    all_attrs = MapSet.put(tile_behavior.attrs, "inactive")
    all_tiles = Enum.reject(Map.keys(tile_behavior.tile_freqs), & &1 in @jokers)
    tile_behavior = %{ tile_behavior | attrs: all_attrs, uuid: Ecto.UUID.generate() }

    # old precalculations
    # available_tiles = Enum.reduce(call_tiles, MapSet.new(Utils.strip_attrs(hand)), &MapSet.union(&2, MapSet.new(Utils.strip_attrs(&1)))) |> MapSet.delete(:"1j")
    # possible_base_tiles = available_tiles
    # # this is needed since if there are no suited tiles except suited dragons, there won't be a base tile to reach all possible dragons
    # |> MapSet.put(:"1m")
    # # this is needed since it's not guaranteed that offset 0 exists
    # |> Enum.flat_map(fn tile -> [tile, Match.offset_tile(tile, 10, tile_behavior, true), Match.offset_tile(tile, 20, tile_behavior, true)] end)
    # |> MapSet.new()
    # |> MapSet.delete(nil)

    # arrange the given hand (which may contain jokers) to match any of the match definitions
    # permutations = [["A", "B", "C"], ["A", "C", "B"], ["B", "A", "C"], ["B", "C", "A"], ["C", "A", "B"], ["C", "B", "A"]]
    permutations = [["A", "B", "C"], ["A", "C", "B"]]
    for am_match_definition <- List.wrap(am_match_definitions), is_american_match_definition?(am_match_definition), [a, b, c] <- permutations, reduce: nil do
      nil ->
        # remove each group in the definition separately
        # e.g. "FF 2024a 4444b 4444c"
        # removes these: [
        #   unsuited: [["1f", "2f", "3f", "4f", "1g", "2g", "3g", "4g"], 2],
        #   a: ["2", "0", "2", "4"],
        #   b: ["4", "4", "4", "4"],
        #   c: ["4", "4", "4", "4"]
        # ]
        # 
        # turn each of those items into a match definition that looks like [[groups, 1]]
        match_definitions = am_match_definition
        |> preprocess_american_match_definition()
        |> Enum.map(fn groups ->
          for {suit, group} <- groups do
            # turn group into a match definition using the base tile and suit
            case suit do
              :unsuited -> group
              :a -> [[Enum.map(group, &translate_letter_to_tile_spec(&1, a))], 1]
              :b -> [[Enum.map(group, &translate_letter_to_tile_spec(&1, b))], 1]
              :c -> [[Enum.map(group, &translate_letter_to_tile_spec(&1, c))], 1]
            end
          end
          # convert [[["9m", "9m", "9m", "9m", "9m"]], 1] -> [["9m"], 5]
          |> Enum.map(fn [groups, num] ->
            all_same = Enum.all?(groups, &is_list(&1) and Enum.all?(&1, fn tile -> tile == Enum.at(&1, 0) end))
            if all_same do
              len = length(Enum.at(groups, 0))
              groups = Enum.map(groups, fn [t | _] -> t; x -> x end)
              [groups, len * num]
            else [groups, num] end
          end)
        end)

        to_group = fn group -> cond do
          is_list(group) -> Enum.map(group, &Atom.to_string/1)
          is_atom(group) -> Atom.to_string(group)
          true           -> group
        end end

        # calculate which base tiles will make the offsets in match_definition match the hand
        Enum.flat_map(match_definitions, fn match_definition ->
          all_offsets = for [groups, _num] <- Enum.filter(match_definition, &is_list/1),
                            group <- Enum.reject(groups, & &1 in MatchOld.group_keywords()),
                            offset <- (if is_list(group) do group else [group] end),
                            into: MapSet.new(), do: offset
          # we can then derive the base tiles to reify the match definition
          #   into something we can check the given hand/calls against
          match_definition = match_definition
          |> Enum.with_index()
          |> Enum.sort_by(fn {[_groups, num], _i} -> num end)
          base_tiles = hand
          |> Utils.strip_attrs()
          |> Enum.flat_map(&Map.get(tile_behavior.mappings, &1, []))
          |> MapSet.new()
          base_tiles = if :any in base_tiles do MapSet.new(all_tiles) else base_tiles end
          |> MapSet.union(MapSet.new(MatchOld.collect_base_tiles(hand, calls, all_offsets, tile_behavior)))
          for base_tile <- base_tiles do
            for {[groups, num], orig_ix} <- match_definition, reduce: {hand, call_tiles, []} do
              {hand, calls, nil} -> {hand, calls, nil}
              {hand, calls, ret} ->
                # apply offsets to the group using the base tile
                groups = groups
                |> Enum.map(&MatchOld.apply_base_tile_to_group(&1, base_tile, tile_behavior))
                |> Utils.strip_attrs()
                # continue if this is a valid group
                # we'll attempt to pick up tiles from hand/calls to match this group
                if nil not in groups do
                  # first, check if this group matches a call exactly
                  i = Enum.find_index(calls, fn call ->
                    jokerless = Utils.replace_jokers(call, @jokers, tile_behavior)
                    # check how many tiles in jokerless match the ones in groups
                    #   if equal, we found our group
                    Utils.count_tiles(jokerless, groups) == num
                  end)
                  if i != nil do
                    # if so, use that call directly
                    {call, calls} = List.pop_at(calls, i)
                    {hand, calls, [{call, num, orig_ix} | ret]}
                  else
                    # if not, we remove groups one at a time from hand
                    # first we remove tiles from hand, ignoring jokers
                    # then we're left with the remaining tiles, so we remove that number of jokers
                    new_hand = Enum.reduce_while(1..num, hand, fn _i, hand_acc ->
                      # first phase: remove a nonjoker group
                      new_hand = Enum.find_value(groups, fn group ->
                        # calls were taken care of above, so we can just focus on hand
                        # we need to turn atoms into strings to make a group that Match likes
                        group = to_group.(group)
                        # this is amerijong so any given removal
                        #   can't really preclude other removal possibilities
                        #   thus we don't need to exhaustively remove
                        Match.remove_group(hand_acc, group, tile_behavior, false, [base_tile])
                        # remove_group with exhaustive=false gives either empty (failure)
                        #   or a singleton list (success), so we extract
                        |> Enum.at(0)
                        # |> IO.inspect(label: "hand after removing #{num} #{inspect(group)} from #{inspect(hand_acc)}")
                      end)
                      if new_hand != nil do
                        # if the match succeeded, keep removing until we remove num-1 groups
                        # num-1 because we only need num-1 separators to split the hand into num groups
                        {:cont, new_hand}
                      else
                        # failed to match, give up
                        {:halt, nil}
                      end
                    end)
                    if new_hand != nil do
                      # take (hand -- new_hand) to be the removed part, which we store as new_group
                      # (we use try_remove_all_tiles over (--), since tiles have attrs)
                      # later, arrange_american_group/3 will sort 2024, NEWS etc
                      #   according to the corresponding match_definition
                      new_group = Match.try_remove_all_tiles(hand, new_hand, %{}, all_attrs) |> Enum.at(0)

                      # if new_group == nil or length(new_group) >= 5 do
                      #   IO.inspect(hand, label: "after removing #{{groups, num}|> inspect(charlists: :as_lists, limit: :infinity)} from hand")
                      #   IO.inspect(new_hand, label: "got new_hand")
                      #   IO.inspect(new_group, label: "therefore new_group is")
                      # end
                      new_group = case {groups, num} do
                        # first case: groups that are just a collection of diff tiles, gets rearranged to match the defn
                        {[group], 1} -> arrange_american_group(if is_list(group) do group else [group] end, new_group, tile_behavior)
                        # second case: groups that are the same tile repeated, just get sorted
                        # this is just to sort the greyed-out inactive tiles onto one side
                        _            -> Utils.sort_tiles(new_group)
                      end
                      # add new_group to accumulator
                      {new_hand, calls, [{new_group, num, orig_ix} | ret]}
                    else
                      # if am_match_definition == "11a 222a 33a 444a 5555a" do
                      # if base_tile == :"5m" do
                      #   expected_new_hand_length = length(hand) - length(groups |> Enum.at(0) |> List.wrap()) * num
                      #   IO.puts("Failed to complete #{am_match_definition} for #{inspect(hand)} / #{inspect(calls)} while removing groups #{{groups, num}|> inspect(charlists: :as_lists, limit: :infinity)} (expected length #{expected_new_hand_length}, got #{new_hand |> inspect(charlists: :as_lists, limit: :infinity)})")
                      # end
                      {[], [], nil}
                    end
                  end
                else
                  # IO.puts("Failed to complete #{am_match_definition} for #{inspect(hand)} / #{inspect(calls)}")
                  {[], [], nil}
                end
            end
          end
        end)
        # we don't check for empty hand after removing specified tiles, since this procedure is used with larger hands
        # just to see if such a hand can be arranged with the given tiles (i.e. dead hand checking)
        |> Enum.reject(fn {_hand, _calls, ret} -> ret == nil end) 
        |> Enum.min_by(fn {_hand, _calls, ret} ->
          # try to minimize "inactive" tiles in jokerless groups
          ret
          |> Enum.filter(fn {_group, orig_num, _orig_ix} -> orig_num <= 2 end)
          |> Enum.map(fn {group, _orig_num, _orig_ix} -> Enum.count(group, &Utils.has_attr?(&1, "inactive")) end)
          |> Enum.sum()
        end, &<=/2, fn -> nil end) 
        |> case do
          nil -> nil
          {_hand, _calls, ret} ->
            tiles = Enum.flat_map(ret, fn {group, _orig_num, _orig_ix} -> group end)
            if Utils.has_matching_tile?(tiles, @jokers -- [:"1j"]) do
              # have vietnamese jokers, don't distribute
              ret
              |> Enum.sort_by(fn {_group, _orig_num, orig_ix} -> orig_ix end)
              |> Enum.map(fn {group, _orig_num, _orig_ix} -> group end)
            else
              # try to distribute remaining jokers such that each group gets roughly the same number of jokers assigned
              ret = ret
              |> Enum.sort_by(fn {_group, _orig_num, orig_ix} -> orig_ix end)
              |> Enum.map(fn {group, orig_num, orig_ix} -> {orig_num - length(group), orig_num, group, orig_ix} end)
              for joker <- hand, Utils.strip_attrs(joker) == :"1j", reduce: ret do
                ret ->
                  {r, n, g, i} = Enum.max(ret)
                  if r <= 0 do ret else List.replace_at(ret, i, {r-1, n, g ++ [joker], i}) end
              end
              |> Enum.map(fn {_remaining, _orig_num, group, _orig_ix} -> group end)
            end
        end
      ret -> ret
    end
  end

  def declare_dead_hand(state, seat, dead_seat) do
    past_charleston = "match_start" not in state.players[seat].status
    we_are_not_dead = "dead_hand" not in state.players[seat].status
    they_are_not_dead = "dead_hand" not in state.players[dead_seat].status
    no_one_is_declaring = Enum.all?(state.players, fn {_seat, player} -> not Enum.any?(["declare_shimocha_dead", "declare_toimen_dead", "declare_kamicha_dead"], fn status -> status in player.status end) end)
    dead_seat_has_calls = not Enum.empty?(state.players[dead_seat].calls)
    if past_charleston and we_are_not_dead and they_are_not_dead and no_one_is_declaring and dead_seat_has_calls do
      push_message(state, player_prefix(state, seat) ++ [%{text: "is considering declaring a player's hand dead"}])
      declare_dead_status = case Utils.get_relative_seat(seat, dead_seat) do
        :shimocha -> "declare_shimocha_dead"
        :toimen -> "declare_toimen_dead"
        :kamicha -> "declare_kamicha_dead"
      end
      state = update_player(state, seat, &%{ &1 | status: MapSet.put(&1.status, declare_dead_status) })
      state = Buttons.recalculate_buttons(state)
      state = broadcast_state_change(state, true)
      state
    else state end
  end

  def get_viable_am_match_definitions(state, seat) do
    # replace winner's hand with :any and check which win definitions match, return those
    # TODO take into account concealed hands
    calls = state.players[seat].calls
    hand_concealed? = Enum.empty?(calls)
    tile_behavior = state.players[seat].tile_behavior
    call_tiles = Utils.replace_jokers_in_calls(calls, @jokers, tile_behavior) |> Enum.flat_map(&Utils.call_to_tiles/1)
    hand = List.duplicate(:any, length(state.players[seat].hand)) ++ call_tiles
    Rules.get(state.rules_ref, :am_yaku, %{})
    |> Map.values()
    |> Stream.uniq_by(& &1.am_match_definitions)
    |> Stream.filter(&hand_concealed? or not &1.concealed)
    |> Stream.flat_map(& &1.am_match_definitions)
    |> Stream.filter(&Match.match_hand(hand, calls, translate_american_match_definitions(&1), tile_behavior))
  end

  def check_dead_hand(state, seat) do
    viable_am_match_definitions = get_viable_am_match_definitions(state, seat)
    # IO.inspect(viable_am_match_definitions, label: "viable_am_match_definitions")

    # at least one win definition must match the hand (entire wall - visible tiles)
    # since our matching mechanism is inefficient for big hands with jokers,
    # use arrange_american_hand instead (this is why we kept around am_match_definition)
    visible_tiles = get_visible_tiles(state) |> Utils.strip_attrs()
    tile_behavior = state.players[seat].tile_behavior
    calls = Utils.replace_jokers_in_calls(state.players[seat].calls, @jokers, tile_behavior)
    call_tiles = Enum.flat_map(state.players[seat].calls, &Utils.call_to_tiles/1)
    |> Utils.strip_attrs()
    hand = (Enum.shuffle(state.wall) ++ call_tiles) -- visible_tiles
    # IO.inspect(Enum.frequencies(visible_tiles), label: "visible")
    # IO.inspect(Enum.frequencies(hand))

    # # debug
    # ret = viable_am_match_definitions
    # |> Enum.map(&{&1, arrange_american_hand([&1], hand, calls, nil, tile_behavior)})
    # |> Map.new()
    # IO.inspect(ret)
    # not Enum.any?(ret, fn {_a, b} -> b != nil end)

    arrangements = viable_am_match_definitions
    |> Stream.map(&arrange_american_hand([&1], hand, calls, tile_behavior))
    |> Stream.reject(& &1 == nil)

    case Enum.take(arrangements, 1) do
      [] -> true
      [arrangement] ->
        push_message(state, [%{text: "Possible hand: "}] ++ Enum.flat_map(arrangement, &Utils.ph/1))
        false
    end
  end

  # using tiles/calls, get a hand that matches the given match definition (omitting any calls that are passed in)
  def instantiate_match_definition(match_definition, tiles, calls, base_tile, tile_behavior) do
    unique_ix = Enum.find_index(match_definition, & &1 == "unique")
    nojoker_ix = Enum.find_index(match_definition, & &1 == "nojoker")
    tiles = Utils.strip_attrs(tiles)
    tiles_freqs = Enum.frequencies(tiles)
    calls = Enum.map(calls, &Utils.call_to_tiles/1)
    {joker, nojoker} = for {match_definition_elem, i} <- Enum.with_index(match_definition) do
      unique = unique_ix != nil and i > unique_ix
      case match_definition_elem do
        [groups, num] when num >= 1 ->
          unique = unique or "unique" in groups
          nojoker_ix = if nojoker_ix != nil and i > nojoker_ix do 0 else Enum.find_index(groups, & &1 == "nojoker") end
          instance = case Enum.find(calls, &Enum.any?(groups, fn group -> Match.remove_group(&1, group, tile_behavior, false, [base_tile]) == [[]] end)) do
            # if this group doesn't match a call, instantiate using base tile
            nil ->
              hand = if unique do
                # replace tiles with :ignore until you have the right number of tiles
                # if we have the tile in hand, try to avoid ignoring it if possible
                num_ignores = max(0, Enum.count(groups, & &1 not in MatchOld.group_keywords()) - num)
                groups
                |> Enum.with_index()
                |> Enum.sort_by(fn {group, _i} -> cond do
                  group in MatchOld.group_keywords() -> 2
                  Utils.is_tile(group) and not Utils.has_matching_tile?(tiles, [Utils.to_tile(group)]) -> 0
                  true -> 1
                end end)
                |> Enum.map(fn {_group, i} -> i end)
                |> Enum.take(num_ignores)
                |> Enum.reduce(groups, &List.replace_at(&2, &1, :ignore))
              else
                groups = Enum.reject(groups, & &1 in MatchOld.group_keywords())
                cond do
                  "1j" in groups -> :"1j"
                  "1f" in groups -> :"1f"
                  true ->
                    # prefer choosing the tile that is already in hand
                    Enum.max_by(groups, &Map.get(tiles_freqs, &1 |> List.wrap() |> List.flatten() |> Enum.at(0) |> Utils.to_tile(), 0))
                end
                |> List.duplicate(num)
                |> List.flatten()
              end
              Enum.map(hand, &cond do
                MatchOld.is_offset(&1) -> MatchOld.offset_tile(base_tile, &1, tile_behavior)
                Utils.is_tile(&1) -> Utils.to_tile(&1)
                true -> :ignore # need to use a placeholder so that we can split by nojoker_ix later
              end)
            # otherwise, return that call
            call -> call
          end
          cond do
            nojoker_ix != nil -> Enum.split(instance, nojoker_ix) 
            true -> {instance, []}
          end
        _ -> {[], []}
      end 
    end
    |> Enum.unzip()
    if nil in Utils.strip_attrs(List.flatten(joker ++ nojoker)) do
      nil
    else
      joker = joker |> Enum.map(fn group -> Enum.reject(group, & &1 == :ignore) end) |> Enum.reject(& &1 == [])
      nojoker = nojoker |> Enum.map(fn group -> Enum.reject(group, & &1 == :ignore) end) |> Enum.reject(& &1 == [])

      # break joker into groups of identical tiles, treating flowers as same tile
      # this is so we can do exact matches with calls next
      joker = Enum.flat_map(joker, fn group -> Enum.chunk_while(group, [], fn x, acc ->
        if Enum.empty?(acc) or Utils.same_tile(x, Enum.at(acc, 0), tile_behavior) do
          {:cont, [x | acc]}
        else
          {:cont, acc, [x]}
        end
      end, &{:cont, &1, &1}) end)

      # remove calls from the instantiation -- any american hand must use every existing call
      joker = for call <- calls, reduce: joker do
        [] -> [[nil]]
        [[nil]] -> [[nil]]
        joker ->
          call_as_group = Utils.replace_jokers(call, @jokers, tile_behavior)
          |> Utils.strip_attrs()
          |> Enum.map(&Atom.to_string/1)
          # here we use _remove_group instead of match_hand to ensure the length of the call is matched too
          case Enum.find_index(joker, &Match.remove_group(&1, call_as_group, tile_behavior, false, [base_tile]) == [[]]) do
            nil -> [[nil]] # this instance does not use one of our calls, discard it
            i   -> List.delete_at(joker, i)
          end
      end
      flattened = Enum.concat(joker ++ nojoker)
      if Enum.empty?(flattened) or nil in flattened do nil else {joker, nojoker} end
    end
  end

  def score_hand_difficulty(_am_match_definition, matched_tiles, _missing_tiles, calls, groups, tile_behavior, concealed?, scaling) do

    scaling = if scaling == nil do %{} else scaling end
    {_joker_matched_tiles, hand_matched_tiles} = Keyword.split(matched_tiles, @jokers)
    tile_freqs = hand_matched_tiles
    |> Keyword.values()
    |> Enum.frequencies()

    # remove groups already matched by calls
    groups = for {_name, call} <- calls, reduce: groups do
      [] -> []
      groups ->
        call_as_group = Utils.replace_jokers(call, @jokers, tile_behavior) |> Utils.strip_attrs()
        case Enum.find_index(groups, &Match.try_remove_all_tiles(&1, call_as_group, tile_behavior.aliases, tile_behavior.attrs) == [[]]) do
          nil -> groups # this instance does not use one of our calls, discard it
          i   -> List.delete_at(groups, i)
        end
    end

    # number of missing tiles => amount of difficulty it adds
    nojoker_scaling   = Map.get(scaling, :nojoker, %{})
    concealed_scaling = Map.get(scaling, :concealed, %{})
    exposable_scaling = Map.get(scaling, :exposable, %{})
    # calculate difficulty as some function of shanten
    {_, nojoker_shanten, concealed_shanten, exposable_shanten} = for group <- groups, reduce: {tile_freqs, 0, 0, 0} do
      {tile_freqs, shanten_n, shanten_c, shanten_x} ->
        {tile, num} = {Enum.at(group, 0), length(group)}
        amt = Map.get(tile_freqs, tile, 0)
        used = min(num, amt)
        needed = num - used
        cond do
          num <= 2 -> # nojoker
            increment = Map.get(nojoker_scaling, needed, 0)
            {Map.put(tile_freqs, tile, amt - used), shanten_n + increment, shanten_c, shanten_x}
          concealed? -> # concealed
            increment = Map.get(concealed_scaling, needed, 0)
            {Map.put(tile_freqs, tile, amt - used), shanten_n, shanten_c + increment, shanten_x}
          true -> # exposable
            increment = Map.get(exposable_scaling, needed, 0)
            {Map.put(tile_freqs, tile, amt - used), shanten_n, shanten_c, shanten_x + increment}
        end
    end
    concealed_shanten = max(0, concealed_shanten - Map.get(concealed_scaling, 1, 1))
    # IO.puts("#{am_match_definition} | counts: #{inspect(tile_freqs)}, groups: #{inspect(groups)}, concealed_shanten: #{inspect(concealed_shanten)}, exposable_shanten: #{inspect(exposable_shanten)}")
    nojoker_shanten + concealed_shanten + exposable_shanten
  end

  defmodule AmericanYaku do
    defstruct [
      am_match_definitions: [],
      display_name: "",
      value: 0,
      concealed: false,
      singles: false,
    ]
  end

  defmodule ClosestAmericanHand do
    # tracks a winning hand pattern relative to your current hand's tiles
    defstruct [
      am_match_definition: "",
      pairing_r: %{},
      matching_hand: [],
      arranged_hand: [],
      missing_tiles: [],
      callable_missing_tiles: MapSet.new(),
      difficulty: 0,
      yaku: %AmericanYaku{}
    ]
  end

  def calculate_closest_american_hands(state, seat, num, use_difficulty? \\ true) do
    %{hand: hand, draw: draw, calls: calls, tile_behavior: tile_behavior} = state.players[seat]
    hand_length = length(hand)
    jokerless_tile_behavior = %{ tile_behavior |
      aliases: Map.take(tile_behavior.aliases, [:"1f"]),
      uuid: Ecto.UUID.generate()
    }
    
    hand = Utils.strip_attrs(Utils.sort_tiles(hand) ++ draw)
    indexed_hand = Enum.with_index(hand)
    {indexed_hand_joker, indexed_hand_nojoker} = Enum.split_with(indexed_hand, fn {tile, _j} -> tile in @jokers end)
    joker_indices = MapSet.new(indexed_hand_joker, fn {_tile, i} -> i end)
    hand_freqs = Enum.frequencies(hand)

    # t = System.os_time(:millisecond)
    am_yaku = Rules.get(state.rules_ref, :am_yaku, %{})
    am_yaku = if Enum.empty?(calls) do am_yaku else Map.reject(am_yaku, fn {_, yaku} -> yaku.concealed end) end
    am_yaku = if not Enum.empty?(Debug.debug_am_match_definitions()) do
      Map.take(am_yaku, Debug.debug_am_match_definitions())
    else am_yaku end
    ret = for {am_match_definition, yaku} <- am_yaku do
      Task.async(fn ->
        # pairing = index map from am_match_definition to our hand
        # pairing_r = index map from our hand to am_match_definition
        # missing_tiles = all tiles in am_match_definition that aren't in our hand
        {_edge_cache, {_pairing, pairing_r, matching_hand, missing_tiles, callable_missing_tiles, difficulty}} = for match_definition <- translate_american_match_definitions([am_match_definition]), base_tile <- MatchOld.collect_base_tiles(hand, calls, List.flatten(match_definition), tile_behavior), reduce: {%{}, {%{}, %{}, [], [], MapSet.new(), 100}} do
          {edge_cache, acc} -> case instantiate_match_definition(match_definition, hand, calls, base_tile, tile_behavior) do
            nil -> {edge_cache, acc}
            {matching_groups_joker, matching_groups_nojoker} ->
              matching_hand_joker = Enum.concat(matching_groups_joker)
              matching_hand_nojoker = Enum.concat(matching_groups_nojoker)
              nojoker_start_i = length(matching_hand_joker)
              matching_hand = matching_hand_joker ++ matching_hand_nojoker
              # matching_hand_joker might include tiles with attr "call"
              matching_hand_joker = Utils.strip_attrs(matching_hand_joker)
              # model the problem as a maximum matching problem on bipartite graph (indices of hand and indices of matching_hand)
              # an edge exists if corresponding tiles are the same (according to Utils.same_tile)
              # first populate edge cache with invocations of same_tile
              edge_cache = for tile <- Enum.uniq(matching_hand_joker), tile2 <- Enum.uniq(hand), not Map.has_key?(edge_cache, {tile2, tile, true}), reduce: edge_cache do
                edge_cache -> Map.put(edge_cache, {tile2, tile, true}, Utils.same_tile(tile2, tile, tile_behavior))
              end
              edge_cache = for tile <- Enum.uniq(matching_hand_nojoker), tile2 <- Enum.uniq(hand), tile2 not in @jokers, not Map.has_key?(edge_cache, {tile2, tile, false}), reduce: edge_cache do
                edge_cache -> Map.put(edge_cache, {tile2, tile, false}, Utils.same_tile(tile2, tile, jokerless_tile_behavior))
              end
              # fmt_pairing = &Enum.map(&1, fn {i, j} -> {i, Enum.at(matching_hand, i), j, Enum.at(hand, j)} end)
              # fmt_pairing_r = &Enum.map(&1, fn {i, j} -> {i, Enum.at(hand, i), j, Enum.at(matching_hand, j)} end)

              # build adj graph from these cached edges
              # and use hopcroft-karp to find maximum matching

              # first fill nojoker slots
              adj_nojoker = Map.new(Enum.with_index(matching_hand_nojoker), fn {tile, i} -> {nojoker_start_i + i, for {tile2, j} <- indexed_hand_nojoker, Map.get(edge_cache, {tile2, tile, false}) do j end} end)
              {new_pairing_nonjoker, _new_pairing_nonjoker_r} = Utils.maximum_bipartite_matching(adj_nojoker)

              # then fill joker slots (but with nonjokers)
              adj_joker = Map.new(Enum.with_index(matching_hand_joker), fn {tile, i} -> {i, for {tile2, j} <- indexed_hand_nojoker, Map.get(edge_cache, {tile2, tile, true}) do j end} end)
              {new_pairing_joker, _new_pairing_joker_r} = Utils.maximum_bipartite_matching(adj_joker)
              new_pairing = Map.merge(new_pairing_nonjoker, new_pairing_joker)

              # keep the best matching
              # take the indices (of hand) that are matched with a slot
              # remove the indices corresponding to jokers in hand
              # then compare that with new_pairing
              {best_matching_slots, best_matching_indices} = elem(acc, 0)
              |> Enum.reject(fn {_i, j} -> j in joker_indices end)
              |> Enum.unzip()
              num_best_matching_indices = length(best_matching_indices)
              better_pairing? = cond do
                num_best_matching_indices == 0 -> true
                map_size(new_pairing) == num_best_matching_indices ->
                  # tiebreaker is number of matched nonjoker slots
                  map_size(new_pairing_nonjoker) > Enum.count(best_matching_slots, & &1 >= nojoker_start_i)
                map_size(new_pairing) > num_best_matching_indices -> true
                true -> false
              end
              acc = if better_pairing? do
                # if seat == :east do IO.inspect({fmt_pairing.(new_pairing), fmt_pairing.(new_pairing_nonjoker)}) end
                # then we distribute jokers among remaining joker slots in matching_hand_joker
                # (joker slots are 0..nojoker_start_i-1)
                # try to distribute such that each group gets roughly the same number of jokers assigned
                joker_slots_remaining = if nojoker_start_i > 0 do
                  matching_hand_joker
                  |> Enum.with_index()
                  |> Enum.reject(fn {_tile, i} -> Map.has_key?(new_pairing, i) end)
                  |> Enum.group_by(fn {tile, _i} -> tile end)
                  |> Enum.map(fn {tile, tile_is} -> {length(tile_is), Map.get(hand_freqs, tile, 0), tile_is} end)
                  |> Enum.sort(:desc)
                else [] end
                # if seat == :east do
                #   indexed_hand_joker |> IO.inspect(label: "indexed_hand_joker", charlists: :as_lists, limit: :infinity)
                #   joker_slots_remaining |> IO.inspect(label: "joker_slots_remaining", charlists: :as_lists, limit: :infinity)
                # end
                {joker_fill_pairing, _} = for {joker, j} <- indexed_hand_joker, reduce: {%{}, joker_slots_remaining} do
                  {joker_pairing, []} -> {joker_pairing, []}
                  # {joker_pairing, [{l, f, [{tile, i} | is]} | rest] = joker_slots_remaining} ->
                  {joker_pairing, joker_slots_remaining} ->
                    joker_slots_remaining = Enum.sort(joker_slots_remaining, :desc)
                    k = Enum.find_index(joker_slots_remaining, fn {_l, _f, [{tile, _i} | _is]} -> Utils.same_tile(tile, joker, tile_behavior) end)
                    {i, joker_slots_remaining} = if k != nil do 
                      {{l, f, [{_tile, i} | is]}, rest} = List.pop_at(joker_slots_remaining, k)
                      if l <= 1 do {i, rest} else {i, [{l-1, f, is} | rest]} end
                    else {nil, joker_slots_remaining} end
                    if i != nil do
                      {Map.put(joker_pairing, i, j), joker_slots_remaining}
                    else {joker_pairing, joker_slots_remaining} end
                end
                new_pairing = Map.merge(new_pairing, joker_fill_pairing)
                new_pairing_r = Map.new(new_pairing, fn {i, j} -> {j, i} end)
                # if seat == :east do IO.inspect({fmt_pairing.(new_pairing), fmt_pairing.(joker_fill_pairing)}) end

                # get matched and missing tiles for later use
                missing_tiles = Enum.map(Enum.to_list(0..length(matching_hand)-1) -- Map.keys(new_pairing), fn j -> Enum.at(matching_hand, j) end)
                # if seat == :east do IO.inspect(missing_tiles, label: "missing_tiles") end
                # callable_missing_tiles is used by ai players to check callability 
                callable_missing_tiles = if yaku.concealed do MapSet.new() else MapSet.intersection(MapSet.new(matching_hand_joker), MapSet.new(missing_tiles)) end
                # callable_missing_tiles = matching_hand_joker
                difficulty = if use_difficulty? do
                  matched_tiles = Enum.map(new_pairing_r, fn {i, j} -> {Enum.at(hand, i), Enum.at(matching_hand, j)} end)
                  groups = matching_groups_joker
                  |> Enum.map(&Utils.strip_attrs/1)
                  |> Enum.map(&{Enum.at(&1, 0), length(&1)})
                  groups = Enum.map(matching_hand_nojoker, &{&1, 1}) ++ groups
                  groups = Enum.map(groups, fn {tile, num} -> List.duplicate(tile, num) end)
                  score_hand_difficulty(am_match_definition, matched_tiles, missing_tiles, calls, groups, tile_behavior, yaku.concealed, Rules.get(state.rules_ref, :am_difficulty_scaling))
                else 0 end
                # if seat == :east do IO.inspect({fmt_pairing.(new_pairing), fmt_pairing_r.(new_pairing_r), new_pairing_r}, limit: :infinity, charlists: :as_lists) end
                {new_pairing, new_pairing_r, matching_hand, missing_tiles, callable_missing_tiles, difficulty}
              else acc end
              {edge_cache, acc}
          end
        end
        # if seat == :east do IO.inspect({pairing_r}, charlists: :as_lists) end
        # if am_match_definition in Debug.debug_am_match_definitions() do
        #   IO.inspect({hand, calls, pairing_r})
        # end
        %ClosestAmericanHand{
          am_match_definition: am_match_definition,
          pairing_r: pairing_r,
          matching_hand: matching_hand,
          missing_tiles: missing_tiles,
          callable_missing_tiles: callable_missing_tiles,
          difficulty: difficulty,
          yaku: yaku,
        }
      end)
    end
    |> Task.yield_many(timeout: :infinity)
    |> Enum.map(fn {_task, {:ok, res}} -> res end)
    # remove results where some index in missing_tiles is nil
    |> Enum.reject(&Utils.has_matching_tile?(&1.missing_tiles, [nil]))
    # sort by number of matching tiles
    |> Enum.sort_by(&{-&1.difficulty, map_size(&1.pairing_r)}, :desc)
    # |> then(fn x -> IO.inspect(Stream.map(x, fn {a, p, _} -> {a, map_size(p)} end)); x end)
    # remove empty matches (where 0 tiles match)
    # we use stream so we can lazily pick up the first 5 that work later
    |> Stream.reject(&Enum.empty?(&1.pairing_r))
    # make it look pretty
    |> Stream.map(fn %{
        am_match_definition: am_match_definition,
        pairing_r: pairing_r,
        missing_tiles: missing_tiles,
      } = am_hand ->
      # replace unmatched tiles in hand with missing tiles

      # kept_tiles are tiles in the defn that exist in hand
      # missing_tiles are all other tiles, which we'll add "inactive" to grey them out
      # fixed_hand then combines them into a hand that arrange_american_hand will group
      #   those tiles into groups that appear in the match defn
      # the result is arranged hand, which is a list of groups that we then display
      kept_tiles = Enum.map(Map.keys(pairing_r), fn i -> Enum.at(hand, i) end)
      missing_tiles = Enum.reject(missing_tiles, &Utils.has_attr?(&1, ["_call"]))
      fixed_hand = kept_tiles ++ Utils.add_attr(missing_tiles, ["inactive"])
      if length(fixed_hand) < hand_length do
        IO.puts("Warning: fixed hand #{inspect(fixed_hand)} generated with #{length(fixed_hand)} < #{hand_length} tiles and can never be arranged to match #{am_match_definition}")
      end
      arranged_hand = arrange_american_hand([am_match_definition], fixed_hand, calls, tile_behavior)
      if arranged_hand == nil do
        # if seat == :east do IO.puts("Failed to arrange #{inspect(hand)} => #{inspect(fixed_hand)} / #{inspect(Enum.map(calls, &Utils.call_to_tiles/1))} into #{am_match_definition}") end
        nil
      else
        # IO.puts("#{am_match_definition}\n=> #{inspect(fixed_hand)}\n=> #{inspect(arranged_hand)}")
        arranged_hand = arranged_hand
        |> Enum.intersperse([:"3x"])
        |> Enum.concat()
        %{am_hand | arranged_hand: arranged_hand}
      end
    end)
    # remove hands that failed to arrange
    |> Stream.reject(&is_nil/1)
    |> Enum.take(num)

    # elapsed_time = System.os_time(:millisecond) - t
    # if elapsed_time > 10 do
    #   IO.puts("calculate_closest_american_hands: #{inspect(elapsed_time)} ms")
    # end

    ret
  end
end
