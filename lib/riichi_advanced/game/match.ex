defmodule RiichiAdvanced.Match do
  alias RiichiAdvanced.Constants, as: Constants
  alias RiichiAdvanced.GameState.TileBehavior, as: TileBehavior
  alias RiichiAdvanced.MatchOld, as: MatchOld
  alias RiichiAdvanced.Riichi, as: Riichi
  alias RiichiAdvanced.Utils, as: Utils
  import Bitwise
  use Nebulex.Caching

  @have_cargo System.find_executable("cargo")
  def have_cargo, do: @have_cargo
  if @have_cargo do
    use Rustler, otp_app: :riichi_advanced, crate: "riichiadvanced_match"
  end

  defmodule TileSet do
    @type t :: %__MODULE__{
      hash: integer(),
      attrs: list({integer(), integer()}),
      name: binary() | nil,
      nojoker: boolean(),
    }
    defstruct [
      hash: 1,    # product of primes in attrs
      attrs: [],  # list of {prime, attr bitset}
      name: nil,
      nojoker: false,
    ]
  end

  @any_prime Constants.to_prime(:any)
  # @primes [2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71,73,79,83,89,97,101,103,107,109,113,127,131,137,139,149,151,157,163,167,173,179,181,191,193,197,199,211,223,227,229,233,239,241,251,257,263,269,271,277,281,283,293,307,311,313,317,331,337,347,349,353,359,367,373,379,383,389,397,401,409,419,421,431,433,439,443,449,457,461,463,467,479,487,491,499,503,509,521,523,541,547,557,563,569,571,577,587,593,599,601,607,613,617,619,631,641,643,647,653,659,661,673,677,683,691,701,709,719,727,733,739,743,751,757,761,769,773,787,797,809,811,821,823,827,829,839,853,857,859,863,877,881,883,887,907,911,919,929,937,941,947,953,967,971,977,983,991,997,1009,1013,1019,1021,1031,1033,1039,1049,1051,1061,1063,1069,1087,1091,1093,1097,1103,1109,1117,1123,1129,1151,1153,1163,1171,1181,1187,1193,1201,1213,1217,1223,1229,1231,1237,1249,1259,1277,1279,1283,1289,1291,1297,1301,1303,1307,1319,1321,1327,1361,1367,1373,1381,1399,1409,1423,1427,1429,1433,1439,1447,1451,1453,1459,1471,1481,1483,1487,1489,1493,1499,1511,1523,1531,1543,1549,1553,1559,1567,1571,1579,1583,1597,1601,1607,1609,1613,1619,1621,1627,1637,1657,1663,1667,1669,1693,1697,1699,1709,1721,1723,1733,1741,1747,1753,1759,1777,1783,1787,1789,1801,1811,1823,1831,1847,1861,1867,1871,1873,1877,1879,1889,1901,1907,1913,1931,1933,1949,1951,1973,1979,1987,1993,1997,1999,2003,2011,2017,2027,2029,2039,2053,2063,2069,2081,2083,2087,2089,2099,2111,2113,2129,2131,2137,2141,2143,2153,2161,2179,2203,2207,2213,2221,2237,2239,2243,2251,2267,2269,2273,2281,2287,2293,2297,2309,2311,2333,2339,2341,2347,2351,2357,2371,2377,2381,2383,2389,2393,2399,2411,2417,2423,2437,2441,2447,2459,2467,2473,2477,2503,2521,2531,2539,2543,2549,2551,2557,2579,2591,2593,2609,2617,2621,2633,2647,2657,2659,2663]

  # solve n rooks, returning a list of column indices in ascending order
  # the idea is that each column is an element of the match group,
  # and we want to cover as many as needed (given by num_rooks)
  # each mask tells you which columns are covered by that tile in hand
  #   masks     = list of {bitmask, i}, ith bitmask corresponding to row i, where 1 in the bitmask means you can place a rook there
  #   col_mask  = bitmask, initially all 1s, corresponding to uncovered cols
  #   num_rooks = number of remaining masks
  #   acc       = list of row indices used
  def solve_n_rooks(masks, col_mask, num_rooks) do
    _solve_n_rooks(masks, col_mask, num_rooks, [])
  end
  def _solve_n_rooks(_masks, _col_mask, 0, acc), do: {:ok, Enum.reverse(acc)}
  def _solve_n_rooks(_masks, 0, _num_rooks, _acc), do: nil
  def _solve_n_rooks(masks, col_mask, num_rooks, acc) do
    # basic naive backtracking lol

    # isolate last set bit in cols_left (which is nonzero)
    col = col_mask &&& (-col_mask)

    # remove masks that have been chosen already
    masks = Enum.reject(masks, fn {_mask, i} -> i in acc end)

    # for every mask that covers this col, use it, and recurse to see if there is a soln
    ret = masks
    |> Enum.filter(fn {mask, _i} -> (mask &&& col_mask &&& col) != 0 end)
    |> Enum.reduce_while([], fn {_mask, i}, ret ->
      case _solve_n_rooks(masks, Bitwise.bxor(col_mask, col), num_rooks - 1, [i | acc]) do
        nil         -> {:cont, ret}
        {:ok, soln} -> {:halt, soln}
      end
    end)
    {:ok, ret}
  end

  def solve_n_rooks_exhaustive(masks, col_mask, num_rooks) do
    _solve_n_rooks_exhaustive(masks, col_mask, num_rooks, [])
  end
  def _solve_n_rooks_exhaustive(_masks, _col_mask, 0, acc), do: {:ok, [Enum.reverse(acc)]}
  def _solve_n_rooks_exhaustive(_masks, 0, _num_rooks, _acc), do: nil
  def _solve_n_rooks_exhaustive(masks, col_mask, num_rooks, acc) do
    # basic naive backtracking lol

    # isolate last set bit in cols_left (which is nonzero)
    col = col_mask &&& (-col_mask)

    # remove masks that have been chosen already
    masks = Enum.reject(masks, fn {_mask, i} -> i in acc end)

    # for every mask that covers this col, use it, and recurse to see if there is a soln
    ret = masks
    |> Enum.filter(fn {mask, _i} -> (mask &&& col_mask &&& col) != 0 end)
    |> Enum.reduce_while([], fn {_mask, i}, ret ->
      case _solve_n_rooks_exhaustive(masks, Bitwise.bxor(col_mask, col), num_rooks - 1, [i | acc]) do
        nil         -> {:cont, ret}
        {:ok, soln} -> {:cont, soln ++ ret}
      end
    end)
    {:ok, ret}
  end

  def remove_indices(xs, is) when length(xs) == length(is), do: []
  def remove_indices(xs, is), do: _remove_indices(xs, Enum.sort(is), [], 0)
  defp _remove_indices([], _is, acc, _i), do: Enum.reverse(acc)
  defp _remove_indices(xs, [], acc, _i), do: Enum.reverse(acc, xs)
  defp _remove_indices([_x | xs], [i | is], acc, i), do: _remove_indices(xs, is, acc, i + 1)
  defp _remove_indices([x | xs], is, acc, j), do: _remove_indices(xs, is, [x | acc], j + 1)

  # check if arg1 is a subset of arg2
  def is_subset?(l, r, encoded_aliases, encoded_mapping, encoded_joker_tiles) do
    case subtract(r, l, encoded_aliases, encoded_mapping, encoded_joker_tiles) do
      nil -> false
      _ -> true
    end
  end

  @u256_max 115792089237316195423570985008687907853269984665640564039457584007913129639935

  def count_factors(n, primes) do
    if n > @u256_max do
      _count_factors(n, primes, 0)
    else
      count_factors_fast(n, primes)
    end
  end
  def count_factors_fast(n, primes) do
    # fall back to _count_factors
    _count_factors(n, primes, 0)
  end

  def _count_factors(n, primes, acc)
  def _count_factors(1, _primes, acc), do: acc
  def _count_factors(0, _primes, acc) do
    IO.puts("factor: somehow tried to get the prime decomposition of 0")
    IO.inspect(Process.info(self(), :current_stacktrace))
    acc
  end
  def _count_factors(_n, [], acc), do: acc + 1
  def _count_factors(_n, [0 | _primes], acc) do
    IO.puts("factor: somehow tried to divide by 0")
    IO.inspect(Process.info(self(), :current_stacktrace))
    acc
  end
  def _count_factors(n, [p | primes], acc) when rem(n, p) == 0, do: _count_factors(Integer.floor_div(n, p), [p | primes], acc + 1)
  def _count_factors(n, [_ | primes], acc), do: _count_factors(n, primes, acc)

  # check if first arg has at least the attributes of second arg
  def check_tile_match({p2, battrs2}, {p1, battrs1}) do
    cond do
      p1 != p2 and p1 != @any_prime and p2 != @any_prime -> false
      (battrs1 &&& battrs2) == battrs1 -> true # battrs1 includes battrs2
      true -> false
    end
  end

  def check_equivalence({p2, battrs2}, {p1, battrs1}, encoded_aliases) do
    # joker lookup is basically term rewriting: {tile, attrs} -> {tile, attrs}
    # so just check if an alias for {p2, battrs2} exists that matches {p1, battrs1}
    cond do
      check_tile_match({p2, battrs2}, {p1, battrs1}) -> true
      Enum.any?(Map.get(encoded_aliases, p1, []), fn {battrs, aliases} ->
        (battrs1 &&& battrs) == battrs and Enum.any?(aliases, fn {p3, battrs3} -> check_tile_match({p2, battrs2}, {p3, battrs3 ||| battrs1}) end)
      end) -> true
      Enum.any?(Map.get(encoded_aliases, @any_prime, []), fn {battrs, aliases} ->
        (battrs1 &&& battrs) == battrs and Enum.any?(aliases, fn {p3, battrs3} -> check_tile_match({p2, battrs2}, {p3, battrs3 ||| battrs1}) end)
      end) -> true
      true -> false
    end
  end

  # check that taking `attrs1` out of `attrs2` is possible with attributes
  # returns a list of indices (if exhaustive, a list of list of indices)
  # or nil if no solution
  # 

  def compute_masks(attrs2, attrs1, encoded_aliases) do
    for tile2 <- attrs2 do
      for {tile1, j} <- Enum.with_index(attrs1),
          check_equivalence(tile2, tile1, encoded_aliases),
          reduce: 0 do
        acc -> acc ||| (1 <<< j)
      end
    end
  end
  def subtract_check_attrs([], _attrs1, _encoded_aliases), do: nil
  def subtract_check_attrs(_attrs2, [], _encoded_aliases), do: {:ok, []}
  def subtract_check_attrs(attrs2, attrs1, encoded_aliases) do
    # compute bitmasks where the ith bitmask has jth bit set iff attrs2[i] covers attrs1[j]}
    masks = compute_masks(attrs2, attrs1, encoded_aliases)
    |> Enum.with_index()
    col_mask = Enum.reduce(masks, 0, fn {mask, _i}, acc -> mask ||| acc end)
    # then it's n-rooks on this bit matrix
    # returns indices into attrs2
    with {:ok, indices} <- solve_n_rooks(masks, col_mask, length(attrs1)) do
      cond do
        Enum.empty?(indices) -> nil
        true -> {:ok, indices}
      end
    end
  end
  def subtract_check_attrs_exhaustive([], _attrs1, _encoded_aliases), do: nil
  def subtract_check_attrs_exhaustive(_attrs2, [], _encoded_aliases), do: {:ok, [[]]}
  def subtract_check_attrs_exhaustive(attrs2, attrs1, encoded_aliases) do
    # compute bitmasks where the ith bitmask has jth bit set iff attrs2[i] covers attrs1[j]}
    masks = compute_masks(attrs2, attrs1, encoded_aliases)
    |> Enum.with_index()
    col_mask = Enum.reduce(masks, 0, fn {mask, _i}, acc -> mask ||| acc end)
    # then it's n-rooks on this bit matrix
    # returns indices into attrs2
    with {:ok, indices} <- solve_n_rooks_exhaustive(masks, col_mask, length(attrs1)) do
      cond do
        Enum.empty?(indices) -> nil
        true -> {:ok, indices}
      end
    end
  end
  
  # remove 2nd set (group) from 1st set (hand) to get resulting set, or nil if not removable
  def subtract(%{hash: hash2, attrs: _attrs2} = hand,
               %{hash: hash1, attrs: _attrs1} = group,
               encoded_aliases, encoded_mapping, encoded_joker_tiles) do
    if hash2 == 0, do: raise("subtract: somehow obtained a hash of zero in hand")
    if hash1 == 0, do: raise("subtract: somehow obtained a hash of zero in group")
    if hash2 > @u256_max or hash1 > @u256_max do
      __subtract(hand, group, encoded_aliases, encoded_mapping, encoded_joker_tiles)
    else
      _subtract(hand, group, encoded_aliases, encoded_mapping, encoded_joker_tiles |> Enum.to_list())
    end
  end
  # returns many possible resulting sets instead of just one
  def subtract_exhaustive(%{hash: hash2, attrs: _attrs2} = hand,
                          %{hash: hash1, attrs: _attrs1} = group,
                          encoded_aliases, encoded_joker_tiles) do
    if hash2 == 0, do: raise("subtract: somehow obtained a hash of zero in hand")
    if hash1 == 0, do: raise("subtract: somehow obtained a hash of zero in group")
    if hash2 > @u256_max or hash1 > @u256_max do
      __subtract_exhaustive(hand, group, encoded_aliases, encoded_joker_tiles)
    else
      _subtract_exhaustive(hand, group, encoded_aliases, encoded_joker_tiles |> Enum.to_list())
    end
  end


  def remove_tileset_indices(%{hash: hash, attrs: attrs} = hand, ixs, encoded_joker_tiles) do
    # extract a hash from the given indices in attrs
    divisor = for i <- ixs, reduce: 1 do
      acc -> acc * case Enum.at(attrs, i) do
        {p, _} = tile -> if tile in encoded_joker_tiles or p == @any_prime do 1 else p end
        _             -> 1
      end
    end

    if rem(hash, divisor) != 0 do
      # raise "subtract: tried to divide #{hash} by #{divisor}, hand was #{inspect(hand, limit: :infinity)}, group was #{inspect(group, limit: :infinity)}"
      raise "subtract: tried to divide #{hash} by #{divisor}, hand was #{inspect(hand, limit: :infinity)}"
    end
    %{hand | hash: Integer.floor_div(hash, divisor), attrs: remove_indices(attrs, ixs)}
  end

  defp _subtract(hand, group, encoded_aliases, encoded_mapping, encoded_joker_tiles) do
    __subtract(hand, group, encoded_aliases, encoded_mapping, encoded_joker_tiles |> MapSet.new())
  end
  defp __subtract(%{hash: hash2, attrs: attrs2} = hand,
                  %{hash: hash1, attrs: attrs1, nojoker: nojoker} = _group,
                  encoded_aliases, encoded_mapping, encoded_joker_tiles) do
    hash1 = if nojoker do
      Enum.reduce(attrs1, 1, fn {p, _}, acc -> p * acc end)
    else hash1 end
    encoded_aliases = if nojoker do %{} else encoded_aliases end
    encoded_joker_tiles = if nojoker do %{} else encoded_joker_tiles end

    # put all jokers at the end, so for non-exhaustive searches we guarantee choosing jokers last
    {jokers, nonjokers} = Enum.split_with(attrs2, & &1 in encoded_joker_tiles)
    jokers = Enum.sort_by(jokers, fn joker ->
      entry = Map.get(encoded_mapping, joker, MapSet.new())
      {MapSet.member?(entry, :any), MapSet.size(entry), length(Utils.get_attrs(joker))}
    end)
    attrs2 = nonjokers ++ jokers
    hand = %{hand | attrs: attrs2}

    gcd = Integer.gcd(hash2, hash1)

    # dbg = decode(group, tile_behavior) == [:any]
    # if dbg do
    #   IO.inspect({"asdf", hand, group, jokers, gcd, exhaustive})
    #   IO.inspect({"asdf", decode(hand, tile_behavior), decode(group, tile_behavior), exhaustive})
    #   IO.inspect({"asdfs", length(jokers), length(attrs1), count_factors(gcd, Enum.map(attrs1, fn {p, _} -> p end))})
    # end
    cond do
      length(attrs1) > length(attrs2) ->
        # can't remove more tiles than we have
        nil
      length(jokers) < Enum.count(attrs1, fn {p, _} -> p != @any_prime end) - count_factors(gcd, Enum.map(attrs1, fn {p, _} -> p end)) ->
        # not enough jokers to match unmatched tiles
        nil
      true ->
        # if nojoker, try to divide the jokers' primes with the unmatched primes
        gcd = if nojoker do
          unmatched = Integer.floor_div(hash1, gcd)
          hash3 = Enum.reduce(jokers, 1, fn {p, _}, acc -> p * acc end)
          gcd * Integer.gcd(hash3, unmatched)
        else gcd end 
        divides = gcd == hash1

        # if divides, no need to use jokers
        # otherwise, use jokers, but if not exhaustive, prioritize nonjokers-only if possible
        encoded_aliases = if divides do %{} else encoded_aliases end

        case subtract_check_attrs(nonjokers, attrs1, %{}) do
          {:ok, indices} -> remove_tileset_indices(hand, indices, encoded_joker_tiles)
          _ ->
            with {:ok, indices} <- subtract_check_attrs(attrs2, attrs1, encoded_aliases) do
              remove_tileset_indices(hand, indices, encoded_joker_tiles)
            end
        end
    end
  end

  defp _subtract_exhaustive(hand, group, encoded_aliases, encoded_joker_tiles) do
    __subtract_exhaustive(hand, group, encoded_aliases, encoded_joker_tiles |> MapSet.new())
  end
  defp __subtract_exhaustive(%{hash: hash2, attrs: attrs2} = hand,
                             %{hash: hash1, attrs: attrs1, nojoker: nojoker} = _group,
                             encoded_aliases, encoded_joker_tiles) do
    hash1 = if nojoker do
      Enum.reduce(attrs1, 1, fn {p, _}, acc -> p * acc end)
    else hash1 end
    encoded_aliases = if nojoker do %{} else encoded_aliases end
    encoded_joker_tiles = if nojoker do %{} else encoded_joker_tiles end

    # put all jokers at the end, so for non-exhaustive searches we guarantee choosing jokers last
    {jokers, nonjokers} = Enum.split_with(attrs2, & &1 in encoded_joker_tiles)
    attrs2 = nonjokers ++ jokers
    hand = %{hand | attrs: attrs2}

    gcd = Integer.gcd(hash2, hash1)

    # dbg = decode(group, tile_behavior) == [:any]
    # if dbg do
    #   IO.inspect({"asdf", hand, group, jokers, gcd, exhaustive})
    #   IO.inspect({"asdf", decode(hand, tile_behavior), decode(group, tile_behavior), exhaustive})
    #   IO.inspect({"asdfs", length(jokers), length(attrs1), count_factors(gcd, Enum.map(attrs1, fn {p, _} -> p end))})
    # end
    cond do
      length(attrs1) > length(attrs2) ->
        # can't remove more tiles than we have
        nil
      length(jokers) < Enum.count(attrs1, fn {p, _} -> p != @any_prime end) - count_factors(gcd, Enum.map(attrs1, fn {p, _} -> p end)) ->
        # not enough jokers to match unmatched tiles
        nil
      true ->
        # if nojoker, try to divide the jokers' primes with the unmatched primes
        gcd = if nojoker do
          unmatched = Integer.floor_div(hash1, gcd)
          hash3 = Enum.reduce(jokers, 1, fn {p, _}, acc -> p * acc end)
          gcd * Integer.gcd(hash3, unmatched)
        else gcd end 
        divides = gcd == hash1

        # if divides, no need to use jokers
        # otherwise, use jokers, but if not exhaustive, prioritize nonjokers-only if possible
        encoded_aliases = if divides do %{} else encoded_aliases end

        with {:ok, indices} <- subtract_check_attrs_exhaustive(attrs2, attrs1, encoded_aliases) do
          for ixs <- indices do remove_tileset_indices(hand, ixs, encoded_joker_tiles) end
          |> Enum.uniq()
        end
    end
  end

  # encode first argument A into a number, using second argument B as a dictionary
  # (first item of B = 1, second = 2, third = 4, etc)
  # assumes both inputs are sorted
  def encode_attrs(tile_attrs, all_attrs), do: _encode_attrs(Enum.sort(tile_attrs), Enum.to_list(all_attrs), 0, 1)
  def _encode_attrs(_tile_attrs, [], acc, _inc), do: acc
  def _encode_attrs([], _all_attrs, acc, _inc), do: acc
  def _encode_attrs([l_attr | attrs], [r_attr | all_attrs], acc, inc) do
    cond do
      # match
      l_attr == r_attr -> _encode_attrs(attrs, all_attrs, acc + inc, inc * 2)
      # no match
      l_attr < r_attr  -> _encode_attrs(attrs, [r_attr | all_attrs], acc, inc)
      true             -> _encode_attrs([l_attr | attrs], all_attrs, acc, inc * 2)
    end
  end

  # use tile_behavior.attrs to encode
  def encode(hand, tile_behavior) do
    _encode(hand, tile_behavior.attrs, tile_behavior.encoded_joker_tiles)
  end
  def _encode(hand, all_attrs, encoded_joker_tiles) do
    attrs = for orig_tile <- hand do
      {tile, attrs} = Utils.to_attr_tile(orig_tile)
      attrs = Enum.map(attrs, &String.trim_leading(&1, "_"))
      encoded_attrs = encode_attrs(attrs, all_attrs)
      {Constants.to_prime(tile), encoded_attrs}
    end
    hash = Enum.reduce(attrs, 1, fn {p, _} = tile, acc ->
      if p == @any_prime or tile in encoded_joker_tiles do acc else acc * p end
    end)
    %TileSet{
      hash: hash,
      attrs: attrs,
    }
  end

  def encode_aliases(tile_behavior) do
    _encode_aliases(tile_behavior.aliases, tile_behavior.attrs, tile_behavior.encoded_joker_tiles)
  end
  def _encode_aliases(aliases, all_attrs, encoded_joker_tiles) do
    for {tile, attrs_aliases} <- aliases, reduce: %{} do
      acc ->
        entry = for {attrs, aliases} <- attrs_aliases, reduce: %{} do
          acc2 ->
            encoded_attrs = encode_attrs(attrs, all_attrs)
            encoded_aliases = _encode(aliases, all_attrs, encoded_joker_tiles).attrs
            Map.update(acc2, encoded_attrs, encoded_aliases, &encoded_aliases ++ &1)
        end
        Map.update(acc, Constants.to_prime(tile), entry, &Map.merge(entry, &1))
    end
  end

  def encode_mapping(tile_behavior) do
    _encode_mapping(tile_behavior.mappings, tile_behavior.attrs, tile_behavior.encoded_joker_tiles)
  end
  def _encode_mapping(mapping, all_attrs, _encoded_joker_tiles) do
    for {tile, mappings} <- mapping, into: %{} do
      {tile, attrs} = Utils.to_attr_tile(tile)
      encoded_tile = {Constants.to_prime(tile), encode_attrs(attrs, all_attrs)}
      encoded_mapping = MapSet.new(mappings, fn
        {t, attrs} -> {Constants.to_prime(t), encode_attrs(attrs, all_attrs)}
        t          -> {Constants.to_prime(t), 0}
      end)
      {encoded_tile, encoded_mapping}
    end
  end

  def decode_attrs(attrs, tile_behavior) do
    for {p, attrs} <- attrs do
      tile = Constants.from_prime(p)
      # bitset to attr
      {_, attrs} = for attr <- tile_behavior.attrs, reduce: {attrs, []} do
        {0, acc}     -> {0, acc}
        {attrs, acc} ->
          case attrs &&& 1 do
            0 -> {attrs >>> 1, acc}
            1 -> {attrs >>> 1, [attr | acc]}
          end
      end
      if Enum.empty?(attrs) do tile else {tile, attrs} end
    end
  end

  # use tile_behavior.attrs to decode
  def decode(%{attrs: attrs}, tile_behavior) do
    decode_attrs(attrs, tile_behavior)
  end

  # this is used a lot, especially for determining and processing calls
  def try_remove_all_tiles(hand, tiles, aliases, all_attrs) do
    _try_remove_all_tiles(hand, tiles, aliases, all_attrs)
  end
  def _try_remove_all_tiles(hand, tiles, aliases, all_attrs) do
    __try_remove_all_tiles(hand, tiles, aliases, all_attrs)
  end
  def __try_remove_all_tiles(hand, tiles, aliases, all_attrs) do
    hand_length = length(hand)
    tiles_length = length(tiles)
    cond do
      tiles_length == 0 -> [hand]
      hand_length < tiles_length -> [] # otherwise we'd be trying to remove more tiles than we have altogether
      Enum.empty?(aliases) and hand_length == tiles_length ->
        # we can simply sort and compare pairwise
        hand = Enum.sort(hand)
        tiles = Enum.sort(tiles)
        if Enum.all?(Enum.zip(hand, tiles), fn {t1, t2} ->
          {t1, attrs1} = Utils.to_attr_tile(t1)
          {t2, attrs2} = Utils.to_attr_tile(t2)
          same_id = t1 == t2 or t1 in (aliases |> Map.get(t2, %{}) |> Map.get(attrs2, MapSet.new()))
          same_id and Enum.all?(attrs2, &String.starts_with?(&1, "_") or &1 in attrs1 or ("_" <> &1) in attrs1)
        end) do [[]] else [] end
      hand_length == tiles_length ->
        # sort and compare pairwise, but use same_tile so we're aware of aliases
        hand = Enum.sort(hand)
        tiles = Enum.sort(tiles)
        mappings = for {tile1, attrs_aliases} <- aliases, {attrs, aliases2} <- attrs_aliases, tile2 <- aliases2, reduce: %{} do
          ret ->
            new_tiles = MapSet.new([Utils.add_attr(tile1, attrs)])
            Map.update(ret, tile2, new_tiles, &MapSet.union(&1, new_tiles))
        end
        tile_behavior = %TileBehavior{aliases: aliases, mappings: mappings}
        if Enum.all?(Enum.zip(hand, tiles), fn {t1, t2} -> Utils.same_tile(t1, t2, tile_behavior) end) do [[]] else [] end
      Enum.empty?(aliases) and Enum.all?(hand, &is_atom/1) and Enum.all?(tiles, &is_atom/1) ->
        ret = hand -- tiles
        if length(ret) == hand_length - tiles_length do [ret] else [] end
      true ->
        # check if rust should handle things
        hand_set = _encode(hand, all_attrs, MapSet.new())
        tiles_set = _encode(tiles, all_attrs, MapSet.new())
        # rust's mask size is u64, so can only support 64 tiles in hand
        use_rust = hand_length <= 64 and tiles_length <= 64 and hand_set.hash <= @u256_max and tiles_set.hash <= @u256_max
        if use_rust do
          # encode every tile into a TileSet
          encoded_aliases = _encode_aliases(aliases, all_attrs, MapSet.new())
          case subtract_check_attrs_exhaustive(hand_set.attrs, tiles_set.attrs, encoded_aliases) do
            {:ok, ret} ->
              Enum.map(ret, fn is ->
                # IO.puts("Removing #{inspect(tiles)} from #{inspect(hand)} result is #{inspect(is, charlists: :as_lists)} becomes #{inspect(remove_indices(hand, is) |> Utils.remove_attr(["_hand", "_draw"]))}")
                remove_indices(hand, is)
              end)
            _ -> []
          end
        else
          IO.puts("Falling back to old match engine for hand #{inspect(hand)} and tiles #{inspect(tiles)}")
          # IO.inspect(Process.info(self(), :current_stacktrace))
          mappings = for {tile1, attrs_aliases} <- aliases, {attrs, aliases2} <- attrs_aliases, tile2 <- aliases2, reduce: %{} do
            ret ->
              new_tiles = MapSet.new([Utils.add_attr(tile1, attrs)])
              Map.update(ret, tile2, new_tiles, &MapSet.union(&1, new_tiles))
          end
          tile_behavior = %TileBehavior{aliases: aliases, mappings: mappings}
          ___try_remove_all_tiles(hand, tiles, tile_behavior)
        end
    end
  end
  # we want to try not to remove :any if possible (important for american hands)
  # the return value is acc, it tries not to remove :any
  # acc2 is the case where we do remove :any for the first time
  # return immediately if we remove a non-:any tile
  # otherwise if we reach [] we return acc2 (i.e. we removed :any)
  defp remove_tile(hand, tile, tile_behavior, acc \\ [], acc2 \\ nil)
  defp remove_tile([], _tile, _tile_behavior, _acc, nil), do: []
  defp remove_tile([], _tile, _tile_behavior, _acc, {acc, rest}), do: [Enum.reverse(acc, rest)]
  defp remove_tile([t | rest], tile, tile_behavior, acc, acc2) do
    do_remove = Utils.same_tile(t, tile, tile_behavior)
    cond do
      do_remove and t != :any -> [Enum.reverse(acc, rest)]
      do_remove and acc2 == nil -> remove_tile(rest, tile, tile_behavior, [t | acc], {acc, rest})
      true -> remove_tile(rest, tile, tile_behavior, [t | acc], acc2)
    end
  end
  def ___try_remove_all_tiles(hand, [], _tile_behavior), do: [hand]
  def ___try_remove_all_tiles(hand, [tile | tiles], tile_behavior) when tile_behavior == %{} do
    [tile]
    |> Enum.flat_map(&remove_tile(hand, &1, tile_behavior))
    |> Enum.flat_map(&___try_remove_all_tiles(&1, tiles, tile_behavior))
    |> Enum.uniq()
  end
  def ___try_remove_all_tiles(hand, [tile | tiles], tile_behavior) do
    # remove all tiles, with the first result removing non-jokers over jokers or :any
    tile
    |> Utils.apply_tile_aliases(tile_behavior)
    |> MapSet.to_list()
    |> TileBehavior.sort_by_joker_power(tile_behavior)
    |> Enum.flat_map(&remove_tile(hand, &1, tile_behavior))
    |> Enum.flat_map(&___try_remove_all_tiles(&1, tiles, tile_behavior))
    |> Enum.uniq()
  end

  def elim_group(_hands, [], _encoded_aliases, _encoded_mapping, _encoded_joker_tiles, _exhaustive) do
    IO.puts("Tried to remove an empty group []")
    []
  end
  def elim_group([hand | calls], group, _encoded_aliases, _encoded_mapping, _encoded_joker_tiles, exhaustive) when is_binary(group) do
    # group is a call name, remove one corresponding call
    if exhaustive do
      for {call, i} <- Enum.with_index(calls), call.name == group, do: [hand | List.delete_at(calls, i)]
    else
      case Enum.find_index(calls, & &1.name == group) do
        nil -> []
        i   -> [[hand | List.delete_at(calls, i)]]
      end
    end
  end
  def elim_group([hand | calls], group, encoded_aliases, encoded_mapping, encoded_joker_tiles, exhaustive) when is_list(group) do
    for subgroup <- group, reduce: [[hand | calls]] do
      [] when not exhaustive -> []
      acc when exhaustive -> Enum.flat_map(acc, &elim_group(&1, subgroup, encoded_aliases, encoded_mapping, encoded_joker_tiles, exhaustive))
      acc -> elim_group(acc |> Enum.at(0), subgroup, encoded_aliases, encoded_mapping, encoded_joker_tiles, exhaustive)
    end
  end
  def elim_group([hand | calls], group, encoded_aliases, encoded_mapping, encoded_joker_tiles, exhaustive) do
    if exhaustive do
      from_calls = for {call, i} <- Enum.with_index(calls), is_subset?(group, call, encoded_aliases, encoded_mapping, encoded_joker_tiles), do: [hand | List.delete_at(calls, i)]
      # if length(group.attrs) == 3 do IO.puts("#{inspect(hand)}\n- #{inspect(group)}\n= #{inspect(subtract(hand, group))}") end
      case subtract_exhaustive(hand, group, encoded_aliases, encoded_joker_tiles) do
        nil -> from_calls
        ret ->
          for new_hand <- ret do
            # IO.inspect({hand.attrs, "-", group.attrs, "=", new_hand.attrs}, label: "Subtracting", limit: :infinity)
            # IO.inspect({length(hand.attrs), "-", length(group.attrs), "=", length(new_hand.attrs)}, label: "Subtracting")
            [new_hand | calls]
          end ++ from_calls
      end
    else
      # we prefer removing from calls over from hand
      case Enum.find_index(calls, &is_subset?(group, &1, encoded_aliases, encoded_mapping, encoded_joker_tiles)) do
        nil -> case subtract(hand, group, encoded_aliases, encoded_mapping, encoded_joker_tiles) do
          nil -> []
          ret -> [[ret | calls]]
        end
        i -> [[hand | List.delete_at(calls, i)]]
      end
    end
  end

  def apply_ordering(tile, ordering, base_ordering, attrs \\ []) do
    case tile do
      {tile, _attrs} -> if Enum.empty?(attrs) do Map.get(ordering, tile, base_ordering[tile]) else {Map.get(ordering, tile, base_ordering[tile]), attrs} end
      tile -> Map.get(ordering, tile, base_ordering[tile])
    end
  end

  defp suit_to_offset(tile) do
    cond do
      Riichi.is_manzu?(tile) -> 0
      Riichi.is_pinzu?(tile) -> 10
      Riichi.is_souzu?(tile) -> 20
      true -> nil
    end
  end

  def apply_offset(base_tile, offset, ordering) do
    case apply_offsets(base_tile, [offset], ordering) do
      [t] -> t
      _ -> nil
    end
  end
  # @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:apply_offsets, base_tile, offsets, ordering, uuid})
  def apply_offsets(base_tile, offsets, ordering), do: _apply_offsets(Utils.strip_attrs(base_tile), offsets, ordering, 0, [])
  def _apply_offsets(_base_tile, [], _ordering, n, []) when abs(n) > 100 do
    IO.puts("Infinite loop detected")
    IO.inspect(Process.info(self(), :current_stacktrace))
    nil
  end
  def _apply_offsets(_base_tile, [], _ordering, _n, []), do: nil
  def _apply_offsets(_base_tile, [], _ordering, _n, acc), do: Enum.reverse(acc)
  def _apply_offsets(nil, _offsets, _ordering, _n, _acc), do: nil
  # when offset is a number, convert it into a map
  def _apply_offsets(base_tile, [o | offsets], ordering, n, acc) when is_number(o), do: _apply_offsets(base_tile, [%{"offset" => o} | offsets], ordering, n, acc)
  # when offset is a string, either try it as a tile or a @fixed_offset value
  def _apply_offsets(base_tile, [o | offsets], ordering, n, acc) when is_binary(o) do
    cond do
      Map.has_key?(Constants.fixed_offsets(), o) ->
        tile = Map.get(Constants.fixed_offsets(), o)
        # then shift it based on the base_tile
        suit_offset = suit_to_offset(base_tile)
        if suit_offset == nil do
          # invalid, abort
         nil
        else
          tile = cond do
            tile == :"7z" and suit_offset ==  0 -> :"7z"
            tile == :"7z" and suit_offset == 10 -> :"0z"
            tile == :"7z" and suit_offset == 20 -> :"6z"
            tile == :"0z" and suit_offset ==  0 -> :"0z"
            tile == :"0z" and suit_offset == 10 -> :"6z"
            tile == :"0z" and suit_offset == 20 -> :"7z"
            tile == :"6z" and suit_offset ==  0 -> :"6z"
            tile == :"6z" and suit_offset == 10 -> :"7z"
            tile == :"6z" and suit_offset == 20 -> :"0z"
            true          -> _apply_offsets(tile, [suit_offset], ordering, 0, []) |> Enum.at(0)
          end
          # IO.inspect({base_tile, o, tile})
          _apply_offsets(base_tile, offsets, ordering, n, [tile | acc])
        end
      Utils.is_tile(o) -> _apply_offsets(base_tile, offsets, ordering, n, [Utils.to_tile(o) | acc]) # also handles "any"
      # otherwise, probably a group keyword; ignore
      true -> _apply_offsets(base_tile, offsets, ordering, n, acc)
    end
  end
  # standard case: when offset is a map (so it can specify attrs)
  def _apply_offsets(base_tile, [%{"offset" => o} | _] = os, ordering, n, acc) when is_number(o) and n < o and o >= 10 and (o-n) >= 10, do: _apply_offsets(base_tile |> apply_ordering(ordering.suit_ordering, Constants.suit_ordering()), os, ordering, n+10, acc)
  def _apply_offsets(base_tile, [%{"offset" => o} | _] = os, ordering, n, acc) when is_number(o) and n > o and o <= -10 and (o-n) <= -10, do: _apply_offsets(base_tile |> apply_ordering(ordering.suit_ordering_r, Constants.suit_ordering_r()), os, ordering, n-10, acc)
  def _apply_offsets(base_tile, [%{"offset" => o} | _] = os, ordering, n, acc) when is_number(o) and n < o, do: _apply_offsets(base_tile |> apply_ordering(ordering.ordering, Constants.ordering()), os, ordering, n+1, acc)
  def _apply_offsets(base_tile, [%{"offset" => o} | _] = os, ordering, n, acc) when is_number(o) and n > o, do: _apply_offsets(base_tile |> apply_ordering(ordering.ordering_r, Constants.ordering_r()), os, ordering, n-1, acc)
  # base cases
  def _apply_offsets(base_tile, [%{"offset" => o, "attrs" => attrs} | offsets], ordering, n, acc) when is_number(o) and n == o, do: _apply_offsets(base_tile, offsets, ordering, n, [{base_tile, attrs} | acc])
  def _apply_offsets(base_tile, [%{"offset" => o} | offsets], ordering, n, acc) when is_number(o) and n == o, do: _apply_offsets(base_tile, offsets, ordering, n, [base_tile | acc])
  # for when offset is a tile (non-numeric)
  # this will generate nil if o is not a tile
  def _apply_offsets(base_tile, [%{"tile" => o, "attrs" => attrs} | offsets], ordering, n, acc), do: _apply_offsets(base_tile, offsets, ordering, n, [{Utils.to_tile(o), attrs}| acc])
  def _apply_offsets(base_tile, [%{"offset" => o, "attrs" => attrs} | offsets], ordering, n, acc), do: _apply_offsets(base_tile, offsets, ordering, n, [{Utils.to_tile(o), attrs}| acc])
  def _apply_offsets(base_tile, [%{"tile" => o} | offsets], ordering, n, acc), do: _apply_offsets(base_tile, offsets, ordering, n, [Utils.to_tile(o) | acc])
  def _apply_offsets(base_tile, [%{"offset" => o} | offsets], ordering, n, acc), do: _apply_offsets(base_tile, offsets, ordering, n, [Utils.to_tile(o) | acc])
  def _apply_offsets(base_tile, [o | offsets], ordering, n, acc), do: _apply_offsets(base_tile, offsets, ordering, n, [Utils.to_tile(o) | acc])

  def is_bad_group(nil), do: true
  def is_bad_group({nil, _}), do: true
  def is_bad_group(s) when is_binary(s), do: false # it's a call name
  def is_bad_group(l) when is_list(l), do: Enum.any?(l, &is_bad_group(&1))
  def is_bad_group({t, _attrs}), do: t != :any
  def is_bad_group(_t), do: false # t != :any and t not in all_tiles

  # reifies a group spec into multiple possible groups, including joker usage

  # example input-outputs:

  # [[0, 1, 2], [3, 4, 5], [6, 7, 8]]: [
  #   [[:"1s", :"2s", :"3s"], [:"4s", :"5s", :"6s"], [:"7s", :"8s", :"9s"]],
  #   [[:"1p", :"2p", :"3p"], [:"4p", :"5p", :"6p"], [:"7p", :"8p", :"9p"]],
  #   [[:"1m", :"2m", :"3m"], [:"4m", :"5m", :"6m"], [:"7m", :"8m", :"9m"]]
  # ]

  # [%{"attrs" => ["yaochuu"], "offset" => 0}]: [["9s": ["yaochuu"]]]
  # [%{"attrs" => ["tanyao"], "offset" => 0}]: [["9s": ["tanyao"]]]

  # [%{"attrs" => ["yaochuu"], "offset" => 0}, %{"attrs" => ["yaochuu"], "offset" => 0}, %{"attrs" => ["yaochuu"], "offset" => 0}]: [
  #   ["9s": ["yaochuu"], "9s": ["yaochuu"], "9s": ["yaochuu"]],
  #   ["8s": ["yaochuu"], "8s": ["yaochuu"], "8s": ["yaochuu"]]
  # ]

  # [0, 1, 2]: [
  #   [:"3m", :"4m", :"5m"],
  #   [:"1s", :"2s", :"3s"],
  #   [:"5s", :"6s", :"7s"],
  #   [:"1m", :"2m", :"3m"]
  # ]
  # ["1m"]: [[:"1m"]]
  # ["9m"]: [[:"9m"]]
  # ["1p"]: [[:"1p"]]

  # "daiminkan": ["daiminkan"]
  # "kakan": ["kakan"]

  @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:generate_groups, group, tile_behavior.uuid}, opts: [ttl: :timer.seconds(10)])
  def generate_groups(group, tile_behavior, nojoker) do
    _generate_groups(
      group,
      tile_behavior.base_tiles |> Enum.to_list(),
      tile_behavior.attrs |> Enum.to_list(),
      tile_behavior.encoded_joker_tiles |> Enum.to_list(),
      tile_behavior.ordering,
      nojoker
    )
  end
  def _generate_groups(group, base_tiles, all_attrs, encoded_joker_tiles, ordering, nojoker) do
    __generate_groups(group,
      base_tiles |> MapSet.new(),
      all_attrs |> MapSet.new(),
      encoded_joker_tiles |> MapSet.new(),
      ordering,
      nojoker
    )
  end
  def __generate_groups(group, base_tiles, all_attrs, encoded_joker_tiles, ordering, nojoker) do
    case group do
      [[_ | _] | _] -> Enum.map(base_tiles, &Enum.map(group, fn subgroup -> apply_offsets(&1, subgroup, ordering) end))
      [_ | _] -> Enum.map(base_tiles, &apply_offsets(&1, group, ordering))
      _ ->
        cond do
          MatchOld.is_offset(group) -> Enum.map(base_tiles, &apply_offsets(&1, [group], ordering))
          Utils.is_tile(group) -> [Utils.to_tile(group)]
          is_binary(group) -> if group in MatchOld.group_keywords() do [] else [group] end # call name
          true ->
            IO.puts("Unknown group spec #{inspect(group)}")
            []
        end
    end
    # |> IO.inspect(label: inspect(group))
    |> Enum.reject(&is_bad_group(&1))
    # |> Enum.reject(fn x -> 
    #   ret = is_bad_group(x, tile_behavior)
    #   if ret do IO.inspect(x, label: "bad group #{inspect(group)}") end
    #   ret
    # end)
    |> Enum.uniq()
    # |> IO.inspect(label: inspect(group), limit: :infinity, charlists: :as_lists)
    |> Enum.map(&cond do
      is_binary(&1) -> &1 # pass through call names
      is_list(&1) and is_list(Enum.at(&1, 0)) -> Enum.map(&1, fn subgroup -> _encode(subgroup, all_attrs, encoded_joker_tiles) end)
      is_list(&1) -> _encode(&1, all_attrs, encoded_joker_tiles)
      true -> _encode([&1], all_attrs, encoded_joker_tiles)
    end)
    |> Enum.map(&if is_map(&1) and nojoker do %{&1 | nojoker: true} else &1 end)
  end

  # faster match algorithm for when we're checking against an exact set of tiles
  # basically makes kokushi faster to check, also daisangen etc
  @spec perform_unique_match(data: map()) :: list(list(TileSet.t()))
  def perform_unique_match(data) do
    %{
      tile_behavior: tile_behavior,
      acc: acc,
      groups: groups,
      num: num,
      exhaustive: exhaustive,
      unique: unique,
      debug: debug,
    } = data
    report = if debug do
      line1 = "Acc (before removing #{num} group#{if num == 1 do "" else "s" end} #{inspect(groups, charlists: :as_lists)}):"
      lines = for [hand | calls] <- acc do
        "- (#{count_factors(hand.hash, Enum.map(hand.attrs, fn {p, _} -> p end))}) #{inspect(Utils.sort_tiles(decode(hand, tile_behavior)))} / #{inspect(Enum.map(calls, &Utils.sort_tiles(decode(&1, tile_behavior))))} \\\\#{if unique do " unique" else "" end}#{if exhaustive do " exhaustive" else "" end}"
      end
      [line1 | lines]
    else "" end

    group_tiles = groups
    |> Enum.map(fn
      group when is_list(group) -> Enum.map(group, &Utils.to_tile/1)
      group -> Utils.to_tile(group)
    end)
    |> Enum.map(&encode(List.wrap(&1), tile_behavior))

    num_targets = length(group_tiles)
    cond do
      num_targets < num ->
        if debug do
          line1 = "Failed to find #{num} matching group#{if num == 1 do "" else "s" end})"
          IO.puts(Enum.join(report ++ [line1] ++ [""], "\n"))
        end
        []
      num_targets >= num ->
        new_acc = for hands <- acc do
          # try to remove exactly num of the given groups (in group_tiles) from hand/calls
          {new_hands, remaining, _} = for group <- group_tiles, reduce: {hands, num, num_targets} do
            {hands, 0, groups_left} -> {hands, 0, groups_left} # done, skip the remaining group tiles
            {[hand | calls], remaining, groups_left} ->
              # we need to use subtract in order to handle jokers
              # try removing from calls first
              # IO.inspect([hand | calls], label: "hands")
              case Enum.find_index(calls, &is_subset?(group, &1, tile_behavior.encoded_aliases, tile_behavior.encoded_mapping, tile_behavior.encoded_joker_tiles)) do
                nil ->
                  # remove from hand instead
                  case subtract(hand, group, tile_behavior.encoded_aliases, tile_behavior.encoded_mapping, tile_behavior.encoded_joker_tiles) do
                    nil -> {[hand | calls], remaining, groups_left - 1}    # didn't match
                    ret -> {[ret | calls], remaining - 1, groups_left - 1} # matched and updated
                  end
                ix ->
                  # remove this call
                  {[hand | List.delete_at(calls, ix)], remaining - 1, groups_left - 1}
              end
              
              # |> IO.inspect(label: "result")
          end
          if remaining == 0 do [new_hands] else [] end
        end
        |> Enum.concat()
        if debug do
          line1 = "Acc (after removing #{num} group#{if num == 1 do "" else "s" end}):"
          lines = for [hand | calls] <- new_acc do
            "- (#{count_factors(hand.hash, Enum.map(hand.attrs, fn {p, _} -> p end))}) #{inspect(Utils.sort_tiles(decode(hand, tile_behavior)))} / #{inspect(Enum.map(calls, &Utils.sort_tiles(decode(&1, tile_behavior))))}"
          end
          IO.puts(Enum.join(report ++ [line1 | lines] ++ [""], "\n"))
        end
        new_acc
    end
  end

  @spec perform_standard_match(data: map()) :: list(list(TileSet.t()))
  def perform_standard_match(data) do
    %{
      tile_behavior: tile_behavior,
      acc: acc,
      groups: groups,
      num: num,
      exhaustive: exhaustive,
      unique: unique,
      nojoker: nojoker,
      debug: debug,
    } = data

    # t = System.os_time(:millisecond)

    unique = unique or "unique" in groups
    # take all groups and reify them into actual tiles
    # this reverses the order of groups, which is desirable since nojoker tiles will be first
    # embed nojoker into groups, so we don't need to pass a nojoker flag later on
    {_, groups} = for group <- groups, reduce: {nojoker, []} do
      {nojoker, acc} ->
        # reify each group spec into multiple possible groups
        cond do
          group in MatchOld.group_keywords() ->
            # we only care about the group keyword "nojoker" for now
            # this flags all later groups with nojoker = true
            {nojoker or group == "nojoker", acc}
          Map.has_key?(Constants.fixed_offsets(), group) || is_number(group) ->
            # amerijong offsets
            # return a version of each group for each possible base tile
            base_tiles = MapSet.union(tile_behavior.base_tiles, MapSet.new([:"1m", :"1p", :"1s"]))
            ret = {for base_tile <- base_tiles, into: %{} do
              encoded_groups = generate_groups(group, %{tile_behavior |
                base_tiles: [base_tile],
                uuid: Ecto.UUID.generate()
              }, nojoker)
              {base_tile, encoded_groups}
            end, group}
            {nojoker, [ret | acc]}
          true ->
            # if is_atom(group) do
            #   IO.inspect(Process.info(self(), :current_stacktrace))
            # end
            reified_groups = generate_groups(group, tile_behavior, nojoker)
            # IO.inspect(tile_behavior.tile_freqs, label: inspect(group, charlists: :as_lists), charlists: :as_lists, limit: :infinity)
            # IO.inspect(reified_groups, label: inspect(group, charlists: :as_lists), charlists: :as_lists, limit: :infinity)
            # IO.inspect(length(reified_groups), label: inspect(group, charlists: :as_lists), charlists: :as_lists, limit: :infinity)
            # if length(reified_groups) > 10 do
            #   IO.inspect(tile_behavior.base_tiles, label: "base_tiles")
            #   IO.inspect(reified_groups |> Enum.map(&decode(&1, tile_behavior)), label: inspect(group), limit: :infinity)
            # end
            ret = {reified_groups, group}
            {nojoker, [ret | acc]}
        end
    end

    # if debug do IO.inspect(groups, label: inspect(data.groups), limit: :infinity) end
    # if debug do IO.inspect(tile_behavior.attrs) end
    # if debug do IO.inspect(groups, limit: :infinity, label: "groups") end

    # each acc element is {[hand | calls], remaining_groups, base_suit}
    ret = for j <- (if num == 0 do [1] else 1..abs(num) end), reduce: Enum.map(acc, fn hands -> {hands, groups, nil} end) do
      [] -> []
      hands_groups ->
        report = if debug do
          line1 = "Acc (before removal #{j}/#{num}):"
          line1 = if j == 1 and not Enum.empty?(tile_behavior.mappings) do "Joker mapping: #{inspect(tile_behavior.mappings)}\n" <> line1 else line1 end
          lines = for {[hand | calls], remaining_groups, base_suit} <- hands_groups do
            # groups = Enum.map(remaining_groups, fn {groups, _orig_group} -> Enum.map(groups, &decode(&1, tile_behavior)) end)
            # groups = remaining_groups
            # IO.inspect(remaining_groups, limit: :infinity)
            groups = Enum.map(remaining_groups, fn {_groups, orig_group} -> orig_group end)
            "- (#{count_factors(hand.hash, Enum.map(hand.attrs, fn {p, _} -> p end))}) #{inspect(Utils.sort_tiles(decode(hand, tile_behavior)))} / #{inspect(Enum.map(calls, &Utils.sort_tiles(decode(&1, tile_behavior))))} \\\\ #{inspect(groups, charlists: :as_lists)}#{if unique do " unique" else "" end}#{if exhaustive do " exhaustive" else "" end}#{if nojoker do " nojoker" else "" end}#{if base_suit != nil do " #{base_suit}" else "" end}"
          end
          [line1 | lines]
        else "" end

        hands_groups = if exhaustive do
          for {hands, remaining_groups, base_suit} <- hands_groups,
              {{groups, _orig_group}, i} <- Enum.with_index(remaining_groups),
              base_suit <- (if base_suit == nil and is_map(groups) do Map.keys(groups) else [base_suit] end),
              groups = (if is_map(groups) do Map.get(groups, base_suit) else groups end),
              group <- groups,
              hands <- elim_group(hands, group, tile_behavior.encoded_aliases, tile_behavior.encoded_mapping, tile_behavior.encoded_joker_tiles, exhaustive),
              uniq: true do
            {hands, if unique do List.delete_at(remaining_groups, i) else remaining_groups end, base_suit}
          end
        else
          # only keep one result per base suit
          for {hands, remaining_groups, base_suit} <- hands_groups,
              {{groups, _orig_group}, i} <- Enum.with_index(remaining_groups),
              base_suit <- (if base_suit == nil and is_map(groups) do Map.keys(groups) else [base_suit] end),
              groups = (if is_map(groups) do Map.get(groups, base_suit) else groups end),
              group <- groups,
              hands <- elim_group(hands, group, tile_behavior.encoded_aliases, tile_behavior.encoded_mapping, tile_behavior.encoded_joker_tiles, exhaustive),
              reduce: %{} do
            acc when is_map_key(acc, base_suit) -> acc
            acc -> Map.put(acc, base_suit, {hands, if unique do List.delete_at(remaining_groups, i) else remaining_groups end, base_suit})
          end
          |> Map.values()
          # |> Enum.take(1) # need to see if correctness holds with this line uncommented
        end

        if debug do
          line1 = "Acc (after removal #{j}/#{num}):"
          lines = for {[hand | calls], _remaining_groups, _base_suit} <- hands_groups do
            "- (#{count_factors(hand.hash, Enum.map(hand.attrs, fn {p, _} -> p end))}) #{inspect(Utils.sort_tiles(decode(hand, tile_behavior)))} / #{inspect(Enum.map(calls, &Utils.sort_tiles(decode(&1, tile_behavior))))}"
          end
          IO.puts(Enum.join(report ++ [line1 | lines] ++ [""], "\n"))
        end

        hands_groups
    end
    |> Enum.map(fn {hands, _, _} -> hands end)

    ret
    |> Enum.uniq()
  end

  def gather_offsets(match_definitions) do
    for match_definition <- match_definitions,
        match_elem <- match_definition,
        is_list(match_elem),
        [groups, _num] = match_elem,
        offset <- List.flatten(List.wrap(groups)),
        offset != "any",
        MatchOld.is_offset(offset),
        uniq: true do
      offset
    end
  end

  def encode_hand([hand | calls], tile_behavior) do
    [encode(hand, tile_behavior) | Enum.map(calls, fn {name, call} ->
      ret = encode(call, tile_behavior)
      %{ret | name: name}
    end)]
  end

  def is_any_tile({:any, _}), do: true
  def is_any_tile(_), do: false

  def identify_jokers(initial_hands, encoded_aliases) do
    # scan thru aliases to identify jokers in hand
    for attrs_aliases <- Map.values(encoded_aliases),
        aliases <- Map.values(attrs_aliases),
        hand <- initial_hands,
        b <- hand.attrs,
        Enum.any?(aliases, fn a -> check_equivalence(b, a, encoded_aliases) end),
        uniq: true do b end
  end

  def prepare_tiles([hand | calls], match_definitions, tile_behavior) do
    # let all_tiles = tiles in hand + all joker aliases
    tiles_in_hand = hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1)
    encodable_tiles = Map.keys(tile_behavior.aliases) |> MapSet.new()

    # first pass

    # all tiles = strip_attrs(tiles_in_hand) ++ encodable_tiles
    all_tiles = tiles_in_hand
    |> Enum.map(&Utils.strip_attrs/1)
    |> MapSet.new()
    |> MapSet.union(encodable_tiles)
    |> MapSet.delete(:any)

    # encode hands and attrs_aliases
    tile_behavior = %{tile_behavior | all_tiles: all_tiles, uuid: Ecto.UUID.generate() }
    initial_hands = encode_hand([hand | calls], tile_behavior)
    encoded_aliases = encode_aliases(tile_behavior)
    tile_behavior = %{tile_behavior | encoded_aliases: encoded_aliases, uuid: Ecto.UUID.generate() }

    # find out which tiles are mappable to other tiles (i.e. they are jokers)
    encoded_joker_tiles = identify_jokers(initial_hands, encoded_aliases)
    joker_tiles = encoded_joker_tiles
    |> decode_attrs(tile_behavior)
    |> MapSet.new()

    # use the passed-in base_tiles, otherwise it's all_tiles minus joker_tiles
    base_tiles = MapSet.difference(all_tiles, joker_tiles)
    |> MapSet.delete(:any)

    # also add all offsets of existing tiles
    # we need to do this because jokers/offsets could reify into a tile
    #   that we can't otherwise encode, since it's not in hand
    offset_tiles =
      for base_tile <- base_tiles,
          group = apply_offsets(base_tile, gather_offsets(match_definitions), tile_behavior.ordering),
          not is_bad_group(group),
          offset_tile <- group,
          not is_any_tile(offset_tile),
          into: MapSet.new() do offset_tile end
    all_tiles = all_tiles
    |> MapSet.union(offset_tiles)
    |> MapSet.delete(:any)

    base_tiles = all_tiles
    |> MapSet.difference(joker_tiles)
    |> MapSet.union(MapSet.new([:"1m", :"1p", :"1s"])) # for amerijong
    tile_behavior = %{tile_behavior | all_tiles: all_tiles, base_tiles: base_tiles, encoded_joker_tiles: encoded_joker_tiles, uuid: Ecto.UUID.generate() }

    # encode aliases again, using new all_tiles that includes offset tiles
    encoded_aliases = encode_aliases(tile_behavior) |> TileBehavior.remove_alias_mapsets()
    encoded_mapping = encode_mapping(tile_behavior) |> TileBehavior.remove_mapping_mapsets()
    tile_behavior = %{tile_behavior | encoded_aliases: encoded_aliases, encoded_mapping: encoded_mapping, uuid: Ecto.UUID.generate() }
    # dbg = length(hand) === 14
    # if dbg do
    #   # IO.inspect(gather_offsets(match_definitions))
    #   IO.inspect({"aaa", "aliases", tile_behavior.aliases})
    #   IO.inspect({"aaa", "match_definitions", match_definitions})
    #   IO.inspect({"aaa", "all_tiles", all_tiles})
    #   IO.inspect({"aaa", "encoded_joker_tiles", encoded_joker_tiles})
    #   IO.inspect({"aaa", "joker_tiles", joker_tiles})
    #   IO.inspect({"aaa", "base_tiles", base_tiles})
    #   IO.inspect({"aaa", "offset_tiles", offset_tiles})
    #   IO.inspect({"aaa", "initial_hands", initial_hands})
    #   # IO.inspect({"aaa", "group", generate_groups([0, 1, 2], %{tile_behavior | all_tiles: all_tiles, base_tiles: base_tiles })}, limit: :infinity)
    #   # IO.inspect(Process.info(self(), :current_stacktrace))
    # end
    # IO.inspect({"asdf", tile_behavior.aliases}, limit: :infinity)

    {tiles_in_hand, initial_hands, tile_behavior}
  end

  def remove_match_definition(hand, calls, match_definition, tile_behavior) do
    # check if rust should handle things
    tiles_in_hand = Utils.strip_attrs(hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1))
    hash = tiles_in_hand |> Enum.map(&Constants.to_prime/1) |> Enum.product()
    use_rust = hash <= @u256_max
    if use_rust do
      ret = _remove_match_definition({hand, calls}, match_definition,
        tile_behavior.attrs |> Enum.to_list() |> Enum.sort(),
        tile_behavior.aliases |> TileBehavior.remove_alias_mapsets(),
        tile_behavior.ordering
      )
      # profile()
      ret
    else
      IO.puts("Warning: falling back to elixir remove_match_definition for hand #{inspect(hand)} / #{inspect(calls)} with hash #{hash}")
      # t = System.os_time(:millisecond)
      ret = prepare_tiles([hand | calls], [match_definition], tile_behavior)
      |> __remove_match_definition(match_definition, true)
      # delta = System.os_time(:millisecond) - t
      # if delta > 10 do
      #   IO.puts("remove_match_definition: #{inspect(delta)} ms")
      # end
      ret
    end
  end
  def _remove_match_definition({hand, calls}, match_definition, all_attrs, elixir_aliases, ordering) do
    prepare_tiles([hand | calls], [match_definition], %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      aliases: elixir_aliases |> TileBehavior.restore_alias_mapsets(),
      ordering: ordering,
    }) |> __remove_match_definition(match_definition, true)
  end

  def __remove_match_definition({tiles_in_hand, initial_hands, tile_behavior}, match_definition, decode? \\ false) do
    # early exit if we have more groups than tiles!
    # this is mostly to prevent 14 tile hands, like kokushi, from matching when we have 13 tiles
    debug = "debug" in match_definition
    min_match_length = Enum.reduce(match_definition, 0, fn
      [_match_elem, num], acc -> acc + num
      _, acc -> acc
    end)
    if min_match_length > length(tiles_in_hand) and "restart" not in match_definition and "almost" not in match_definition do
      if debug do IO.puts("Since we only have #{length(tiles_in_hand)} tiles, refusing to match length-#{min_match_length} match #{inspect(match_definition)}") end
      []
    else
      initial_state = %{
        tile_behavior: tile_behavior,
        acc: [initial_hands],
        exhaustive: false,
        unique: false,
        nojoker: false,
        debug: "debug" in match_definition,
      }
      skip_attrs = Enum.all?(tiles_in_hand, fn {_, []} -> true; {_, _} -> false; _ -> true end)
      ret = for match_elem <- match_definition, reduce: initial_state do
        state when state.acc == [] -> state
        state when match_elem == "exhaustive" -> %{state | exhaustive: true}
        state when match_elem == "unique" -> %{state | unique: true}
        state when match_elem == "nojoker" -> %{state | nojoker: true, tile_behavior: TileBehavior.remove_aliases(tile_behavior)}
        state when match_elem == "almost" ->
          # simply add an :any joker to hand
          acc = Enum.map(state.acc, fn [hand | calls] -> [%{hand | hash: @any_prime * hand.hash, attrs: [{@any_prime, 0} | hand.attrs]} | calls] end)
          %{state | acc: acc}
        state when match_elem == "debug" -> state
        state when match_elem == "restart" -> %{state | acc: [initial_hands]}
        state when match_elem == "invert" ->
          [initial_hand | initial_calls] = initial_hands
          acc = Enum.map(state.acc, fn [hand | calls] -> [subtract(initial_hand, hand, tile_behavior.encoded_aliases, tile_behavior.encoded_mapping, tile_behavior.encoded_joker_tiles) | initial_calls -- calls] end)
          %{state | acc: acc}
        state when match_elem == "fail" -> %{state | acc: []}
        state when match_elem == "dismantle_calls" -> %{state | acc: Enum.map(state.acc, fn hands ->
          [Enum.reduce(hands, fn call, acc ->
            %{acc | hash: acc.hash * call.hash, attrs: call.attrs ++ acc.attrs}
          end)]
        end)}
        state when is_binary(match_elem) ->
          IO.puts("Unknown match keyword #{match_elem}")
          state
        state ->
          [groups, num] = match_elem
          data = Map.merge(state, %{groups: groups, num: num})
          new_acc = cond do
            skip_attrs and data.unique and not data.exhaustive and Enum.all?(groups, &Utils.is_tile(&1) or &1 in MatchOld.group_keywords()) -> perform_unique_match(data)
            true -> perform_standard_match(data)
          end
          new_acc = cond do
            num == 0 -> # forward lookahead
              if Enum.empty?(new_acc) do
                []
              else
                if debug do IO.puts("Reverting due to last group being a successful forward lookahead (num=0)") end
                state.acc # revert
              end
            num < 0  -> # negative lookahead
              if Enum.empty?(new_acc) do
                if debug do IO.puts("Reverting due to last group being a successful negative lookahead (num=#{num})") end
                state.acc # revert
              else
                [] # if we matched anything, no we didn't
              end
            true     ->
              if debug do
                if not Enum.empty?(new_acc) do
                  IO.puts("Final result:")
                  for [hand | calls] <- new_acc do
                    IO.puts("- #{inspect(Utils.sort_tiles(decode(hand, tile_behavior)))} / #{inspect(Enum.map(calls, &Utils.sort_tiles(decode(&1, tile_behavior))))}")
                  end
                else
                  IO.puts("Final result: (empty)")
                end
                IO.puts("")
              end
              new_acc
          end
          %{state | acc: new_acc}
      end
      |> Map.get(:acc)
      if decode? do
        Enum.map(ret, fn hands -> Enum.map(hands, &decode(&1, tile_behavior)) end)
      else ret end
    end
  end

  def profile() do end

  defp match_hand_v3(hand, calls, match_definitions, tile_behavior) do
    # check if rust should handle things
    tiles_in_hand = Utils.strip_attrs(hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1))
    hash = tiles_in_hand |> Enum.map(&Constants.to_prime/1) |> Enum.product()
    use_rust = hash <= @u256_max
    if use_rust do
      ret = _match_hand_v3({hand, calls}, match_definitions,
        tile_behavior.attrs |> Enum.to_list() |> Enum.sort(),
        tile_behavior.aliases |> TileBehavior.remove_alias_mapsets(),
        tile_behavior.ordering
      )
      # profile()
      ret
    else
      IO.puts("Warning: falling back to elixir match_hand_v3 for hand #{inspect(hand)} / #{inspect(calls)} with hash #{hash}")
      # t = System.os_time(:millisecond)
      ret = __match_hand_v3(hand, calls, match_definitions, tile_behavior)
      # delta = System.os_time(:millisecond) - t
      # if delta > 10 do
      #   IO.puts("match_hand_v3: #{inspect(delta)} ms")
      # end
      ret
    end
  end
  defp _match_hand_v3({hand, calls}, match_definitions, all_attrs, elixir_aliases, ordering) do
    __match_hand_v3(hand, calls, match_definitions, %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      aliases: elixir_aliases |> TileBehavior.restore_alias_mapsets(),
      ordering: ordering,
    })
  end
  defp __match_hand_v3(hand, calls, match_definitions, tile_behavior) do
    # dbg = Enum.count(hand, & &1 == :"9m") == 1
    # restrict all_tiles to be tiles that exist in hand/calls
    {tiles_in_hand, initial_hands, tile_behavior} = prepare_tiles([hand | calls], match_definitions, tile_behavior)

    # try each match definition in turn
    Enum.any?(match_definitions, fn match_definition ->
      __remove_match_definition({tiles_in_hand, initial_hands, tile_behavior}, match_definition)
      # return if any results exist
      |> Enum.empty?()
      |> Kernel.not()
    end)
  end

  def match_hand(hand, calls, match_definitions, tile_behavior) do
    try do
      match_hand_v3(hand, calls, match_definitions, tile_behavior)
    rescue
      err ->
        IO.puts("Falling back to old match engine for hand #{inspect(hand)}: got error #{inspect(err)}")
        MatchOld.match_hand(hand, calls, match_definitions, tile_behavior)
    end
  end

  def remove_group(hand, group, tile_behavior, exhaustive \\ false, base_tiles \\ nil, debug \\ false) do
    # check if rust should handle things
    hash = Utils.strip_attrs(hand) |> Enum.map(&Constants.to_prime/1) |> Enum.product()
    use_rust = hash <= @u256_max
    if use_rust do
      _remove_group(
        hand, group,
        tile_behavior.attrs |> Enum.to_list(),
        tile_behavior.aliases |> TileBehavior.remove_alias_mapsets(), tile_behavior.ordering,
        debug, exhaustive, Enum.empty?(tile_behavior.mappings),
        base_tiles
      )
    else
      __remove_group(hand, group, tile_behavior, exhaustive, Enum.empty?(tile_behavior.mappings), base_tiles)
    end
  end
  def _remove_group(
    hand, group,
    all_attrs,
    elixir_aliases, ordering,
    _debug, exhaustive, nojoker,
    base_tiles
  ) do
    __remove_group(hand, group, %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      aliases: elixir_aliases |> TileBehavior.restore_alias_mapsets(),
      ordering: ordering,
      }, exhaustive, nojoker, base_tiles)
  end
  def __remove_group(hand, [], _tile_behavior, false, _nojoker, _base_tiles), do: hand
  def __remove_group(hand, [], _tile_behavior, true, _nojoker, _base_tiles), do: [hand]
  def __remove_group(hand, group, tile_behavior, exhaustive, nojoker, base_tiles) do
    {_tiles_in_hand, [initial_hand], tile_behavior} = prepare_tiles([hand], [[[group, 1]]], tile_behavior)
    tile_behavior = if base_tiles != nil do
      %{tile_behavior | base_tiles: base_tiles, uuid: Ecto.UUID.generate()}
    else tile_behavior end

    # debug = group == [-1, %{"attrs" => ["winning_tile"], "offset" => 0}, 1]
    # if debug do
    #   IO.inspect(tile_behavior, charlists: :as_lists, limit: :infinity)
    # end
    group
    |> generate_groups(tile_behavior, nojoker)
    |> Enum.reduce_while([], fn reified_group, acc ->
      subtract_exhaustive(initial_hand, reified_group, tile_behavior.encoded_aliases, tile_behavior.encoded_joker_tiles)
      |> case do
        nil when exhaustive -> {:cont, acc}
        ret when exhaustive -> {:cont, ret ++ acc}
        [ret | _] -> {:halt, [ret]}
        nil -> {:cont, []}
        ret -> {:halt, [ret]}
      end
    end)
    |> case do
      ret when exhaustive -> Enum.map(ret, &decode(&1, tile_behavior))
      [] -> []
      [ret | _] -> [decode(ret, tile_behavior)]
    end
  end


  defp get_waits_v3(hand, calls, match_definitions, tile_behavior) do
    # check if rust should handle things
    tiles_in_hand = Utils.strip_attrs(hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1))
    hash = tiles_in_hand |> Enum.map(&Constants.to_prime/1) |> Enum.product
    use_rust = hash <= @u256_max
    if use_rust do
      ret = _get_waits_v3({hand, calls}, match_definitions,
        tile_behavior.attrs |> Enum.to_list() |> Enum.sort(),
        tile_behavior.aliases |> TileBehavior.remove_alias_mapsets(),
        tile_behavior.ordering,
        Map.keys(tile_behavior.tile_freqs)
      )
      # profile()
      ret
    else
      # t = System.os_time(:millisecond)
      ret = __get_waits_v3(hand, calls, match_definitions, tile_behavior)
      # delta = System.os_time(:millisecond) - t
      # if delta > 10 do
      #   IO.puts("get_waits_v3: #{inspect(delta)} ms")
      # end
      ret
    end
  end
  defp _get_waits_v3({hand, calls}, match_definitions, all_attrs, elixir_aliases, ordering, game_tiles) do
    __get_waits_v3(hand, calls, match_definitions, %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      aliases: elixir_aliases |> TileBehavior.restore_alias_mapsets(),
      ordering: ordering,
      tile_freqs: Map.new(game_tiles, &{&1, 4}),
    })
  end
  # @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:get_waits_v3, hand, calls, match_definitions, TileBehavior.hash(tile_behavior)})
  defp __get_waits_v3(hand, calls, match_definitions, tile_behavior) do
    # basic strategy is to add a custom joker 1x
    # it will start as "all tiles" and progressively split its aliases in half,
    # until it encompasses "all tiles that don't work"
    # then we just take the complement
    all_tiles = Map.keys(tile_behavior.tile_freqs)
    all_tiles -- ___get_waits_v3(hand, calls, match_definitions, tile_behavior, all_tiles)
  end
  defp ___get_waits_v3(_hand, _calls, _match_definitions, _tile_behavior, []), do: []
  defp ___get_waits_v3(hand, calls, match_definitions, tile_behavior, [x]) do
    if match_hand([x | hand], calls, match_definitions, tile_behavior) do
      []
    else
      [x]
    end
  end
  defp ___get_waits_v3(hand, calls, match_definitions, tile_behavior, assignables) do
    tile_behavior_temp = TileBehavior.set_tile_alias(tile_behavior, [:"1x"], assignables)
    if match_hand([:"1x" | hand], calls, match_definitions, tile_behavior_temp) do
      # bisect
      {left, right} = Enum.split(assignables, Integer.floor_div(length(assignables), 2))
      left2 = ___get_waits_v3(hand, calls, match_definitions, tile_behavior, left)
      right2 = ___get_waits_v3(hand, calls, match_definitions, tile_behavior, right)
      left2 ++ right2
    else assignables end
  end

  def get_waits(hand, calls, match_definitions, tile_behavior) do
    get_waits_v3(hand, calls, match_definitions, tile_behavior)
  end

  # @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:get_waits_and_ukeire_v2, hand, calls, match_definitions, visible_tiles, tile_behavior.uuid}, opts: [ttl: :timer.seconds(10)])
  defp get_waits_and_ukeire_v2(hand, calls, match_definitions, visible_tiles, tile_behavior) do
    waits = get_waits_v3(hand, calls, match_definitions, tile_behavior)
    # make all attrs salient so we can subtract correctly
    visible_tiles = Utils.to_salient_attrs(visible_tiles)
    tile_freqs = Map.new(tile_behavior.tile_freqs, fn {k, v} -> {Utils.to_salient_attrs(k), v} end)
    freqs = Utils.inverse_frequencies(visible_tiles, %{tile_behavior | tile_freqs: tile_freqs})
    Map.new(waits, &{&1, Map.get(freqs, &1, 0)})
  end

  def get_waits_and_ukeire(hand, calls, match_definitions, visible_tiles, tile_behavior) do
    get_waits_and_ukeire_v2(hand, calls, match_definitions, visible_tiles, tile_behavior)
  end


  # given a 14-tile hand, and match definitions for 13-tile hands,
  # return all the (unique) tiles that are not needed to match the definitions
  @u256_max 115792089237316195423570985008687907853269984665640564039457584007913129639935
  @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:get_unneeded_tiles_v2, hand, calls, match_definitions, tile_behavior.uuid}, opts: [ttl: :timer.seconds(10)])
  def get_unneeded_tiles_v2(hand, calls, match_definitions, tile_behavior) do
    # check if rust should handle things
    tiles_in_hand = Utils.strip_attrs(hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1))
    hash = tiles_in_hand |> Enum.map(&Constants.to_prime/1) |> Enum.product()
    use_rust = hash <= @u256_max
    tile_behavior = MatchOld.filter_irrelevant_tile_aliases(tile_behavior, hand ++ Enum.flat_map(calls, &Utils.call_to_tiles/1))
    if use_rust do
      ret = _get_unneeded_tiles_v2({hand, calls}, match_definitions,
        tile_behavior.attrs |> Enum.to_list() |> Enum.sort(),
        tile_behavior.aliases |> TileBehavior.remove_alias_mapsets(),
        tile_behavior.ordering
      )
      # profile()
      ret
    else
      # t = System.ordering_rs_time(:millisecond)
      ret = get_unneeded_tiles_v1(hand, calls, match_definitions, tile_behavior)
      # delta = System.os_time(:millisecond) - t
      # if delta > 10 do
      #   IO.puts("get_unneeded_tiles_v2: #{inspect(delta)} ms")
      # end
      ret
    end
  end
  # (this should be replaced by rust, otherwise call v1)
  defp _get_unneeded_tiles_v2({hand, calls}, match_definitions, all_attrs, elixir_aliases, ordering) do
    get_unneeded_tiles_v1(hand, calls, match_definitions, %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      aliases: elixir_aliases |> TileBehavior.restore_alias_mapsets(),
      ordering: ordering,
    })
  end

  # given a 14-tile hand, and match definitions for 13-tile hands,
  # return all the (unique) tiles that are not needed to match the definitions
  # @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:get_unneeded_tiles_v1, hand, calls, match_definitions, TileBehavior.hash(tile_behavior)})
  def get_unneeded_tiles_v1(hand, calls, match_definitions, tile_behavior) do
    # t = System.os_time(:millisecond)
    ret = if not Enum.empty?(match_definitions) do
      # # method 1: keep tiles in hand that are not needed to match the given match definitions
      # ret = hand
      # |> Enum.uniq()
      # |> Enum.filter(&match_hand(hand -- [&1], calls, match_definitions, tile_behavior))

      # # method 2: remove each match definition individually and take union of all leftover tiles
      # note: doesn't work if you have 2+ extra tiles
      # {leftover_tiles, _} = Enum.map(match_definitions, fn match_definition ->
      #   Task.async(fn -> Match.remove_match_definition(hand, calls, match_definition, tile_behavior) end)
      # end)
      # |> Task.yield_many(timeout: :infinity)
      # |> Enum.flat_map(fn {_task, {:ok, res}} -> res end)
      # |> Enum.unzip()
      # ret = leftover_tiles
      # |> Enum.concat()
      # |> Enum.uniq()
      # |> IO.inspect()

      # # method 3: method 2, but make each match definition non-exhaustive to get an initial set,
      # #           then use method 1 on the remaining tiles
      # {leftover_tiles, _} = Enum.map(match_definitions, fn match_definition ->
      #   match_definition = Enum.reject(match_definition, & &1 == "exhaustive")
      #   Task.async(fn -> Match.remove_match_definition(hand, calls, match_definition, tile_behavior) end)
      # end)
      # |> Task.yield_many(timeout: :infinity)
      # |> Enum.flat_map(fn {_task, {:ok, res}} -> res end)
      # |> Enum.unzip()
      # leftover_tiles = Enum.concat(leftover_tiles) |> IO.inspect(label: "a")
      # remaining = Enum.uniq(hand -- leftover_tiles)
      # ret = Enum.filter(remaining, &match_hand(hand -- [&1], calls, match_definitions, tile_behavior)) |> IO.inspect(label: "b")
      # ret = Enum.uniq(ret ++ leftover_tiles)
      # ret |> IO.inspect(label: "c")

      # # method 4: same as method 3 but we already have an initial set from above
      # remaining = Enum.uniq(hand) -- unneeded
      # IO.puts("get_unneeded_tiles: now checking each of #{inspect(remaining)} individually")
      # ret = Enum.filter(remaining, &match_hand(hand -- [&1], calls, match_definitions, tile_behavior))
      # ret = Enum.uniq(ret ++ unneeded)
      # ret

      # method 5: same as method 4 but parallel
      remaining = Enum.uniq(hand)
      # IO.puts("get_unneeded_tiles: now checking each of #{inspect(remaining)} individually")
      ret = for tile <- remaining do
        Task.async(fn -> if match_hand(hand -- [tile], calls, match_definitions, tile_behavior) do [tile] else [] end end)
      end
      |> Task.yield_many(timeout: :infinity)
      |> Enum.flat_map(fn {_task, {:ok, res}} -> res end)
      |> Enum.uniq()
      ret
      # i think a good method 6 is to use prepend_group_all on individual groups in a match definition
      # like take all the groups appearing in match definitions
      # then take each group, say [groups, n]
      # use prepend_group_all to get all instances of removing n of those groups
      # oh, but what if groups is multiple groups?

    else [] end

    # elapsed_time = System.os_time(:millisecond) - t
    # if elapsed_time > 250 do
    #   IO.puts("get_unneeded_tiles: #{inspect(elapsed_time)} ms")
    # end
    ret
  end

  def needed_for_hand(hand, calls, tile, match_definitions, tile_behavior) do
    not Utils.has_matching_tile?([tile], get_unneeded_tiles_v2(hand, calls, match_definitions, tile_behavior))
  end

  def prepend_group(hand, calls, group, win_definitions, tile_behavior) do
    # return hand, but reordered so that all `group` are at the front (after existing prepended groups)
    # if no `group`s exist, return hand unchanged
    # hand is expected to be tenpai for N sets and a pair

    # split at the last :separator in hand
    # we will only arrange the contents of the hand after that
    ix = Enum.find_index(Enum.reverse(hand), & &1 == :separator)
    {prearranged, hand} = if ix == nil do {[], hand} else Enum.split(hand, length(hand) - ix) end
    prearranged_as_calls = prearranged
    |> Utils.split_on(:separator)
    |> Enum.reject(&Enum.empty?/1)
    |> Enum.map(&{"", &1})
    calls = calls ++ prearranged_as_calls

    # add "dismantle_calls" in case `group` contains multiple sets
    win_definitions = Enum.map(win_definitions, &["dismantle_calls" | &1])

    hand_groups = MatchOld.extract_groups(hand, group, tile_behavior)

    # `hand_groups` is sorted starting with greatest number of groups
    # if we have {hand, [group1, group2, group3]} and it matches,
    # then {hand ++ group1, [group2, group3]} also obviously matches
    # use this to reduce the number of calls to `match_hand`

    # also, we want to remove a maximal number of groups that matches
    # so if we ever find a matching solution with e.g. 3 groups,
    # drop all `hand_groups` with less than 3 groups

    {hand_groups, _cache, _max_groups} = for {hand, groups} <- hand_groups, reduce: {[], [], 0} do
      # {return value, groups that match, the largest number of groups in cache}
      {acc, cache, max_groups} ->
        groups_set = MapSet.new(groups)
        num_groups = MapSet.size(groups_set)
        cond do
          # ignore if num of groups is less than highest seen so far
          num_groups < max_groups -> {acc, cache, max_groups}
          # check cache to see if a larger set of groups matched; if so, this obviously matches
          Enum.any?(cache, &MapSet.subset?(groups_set, &1)) -> {[{hand, groups} | acc], cache, max_groups}
          # otherwise call the match function to see if these groups match
          match_hand(hand, calls ++ Enum.map(groups, &{"", &1}), win_definitions, tile_behavior) ->
            {[{hand, groups} | acc], [groups_set | cache], max(num_groups, max_groups)}
          true -> {acc, cache, max_groups}
        end
    end
    hand_groups
    |> Enum.map(fn {hand, groups} ->
      new_groups = groups
      |> Enum.sort_by(fn [t | _] -> Constants.sort_value(t) end)
      |> Enum.map(& &1 ++ [:separator]) # add a spacing marker after each group
      |> Enum.concat()
      prearranged ++ new_groups ++ hand
    end)
    |> then(& &1 ++ [prearranged ++ hand]) # append original hand
  end
  def prepend_group_all(hands, calls, group, win_definitions, tile_behavior) do
    hands = Enum.flat_map(hands, &prepend_group(&1, calls, group, win_definitions, tile_behavior))
    if Enum.empty?(hands) do [] else
      num_ungrouped_tiles = Enum.map(hands, &Utils.split_on(&1, :separator) |> Enum.at(-1) |> length())
      min_ungrouped_tiles = Enum.min(num_ungrouped_tiles)
      hands
      |> Enum.zip(num_ungrouped_tiles)
      |> Enum.filter(fn {_hand, num} -> num == min_ungrouped_tiles end)
      |> Enum.map(fn {hand, _num} -> hand end)
    end
  end

  def separate_standard_winner_hand(smt_hand, smt_calls, calls, tile_behavior, joker_assignment, win_definitions) do
    # check if rust should handle things
    tiles_in_hand = List.flatten([smt_hand | smt_calls])
    hash = tiles_in_hand |> Enum.map(&Constants.to_prime/1) |> Enum.product()
    use_rust = hash <= @u256_max
    if use_rust do
      ret = _separate_standard_winner_hand(
        {smt_hand, calls},
        tile_behavior.attrs |> Enum.to_list() |> Enum.sort(),
        tile_behavior.ordering,
        joker_assignment,
        win_definitions
      )
      # profile()
      ret
    else
      IO.puts("Warning: falling back to elixir separate_standard_winner_hand for hand #{inspect(smt_hand)} / #{inspect(calls)} with hash #{hash}")
      # t = System.os_time(:millisecond)
      ret = __separate_standard_winner_hand(smt_hand, smt_calls, calls, tile_behavior, joker_assignment, win_definitions)
      # delta = System.os_time(:millisecond) - t
      # if delta > 10 do
      #   IO.puts("match_hand_v3: #{inspect(delta)} ms")
      # end
      ret
    end
  end
  def _separate_standard_winner_hand({smt_hand, calls}, all_attrs, ordering, joker_assignment, win_definitions) do
    __separate_standard_winner_hand(smt_hand, Enum.flat_map(calls, &Utils.call_to_tiles/1), calls, %TileBehavior{
      attrs: all_attrs |> MapSet.new(),
      ordering: ordering,
    }, joker_assignment, win_definitions)
  end
  def __separate_standard_winner_hand(smt_hand, smt_calls, calls, tile_behavior, joker_assignment, win_definitions) do
    # replace all hand jokers with their assigned values
    assigned_hand = smt_hand
    |> Enum.with_index()
    |> Enum.map(fn {tile, i} -> case Map.get(joker_assignment, i, nil) do
      nil -> tile
      ret -> ret |> Utils.add_attr(["joker#{i}"])
    end end)
    assigned_calls = smt_calls
    |> Enum.concat()
    |> Enum.with_index()
    |> Enum.map(fn {tile, i} -> case Map.get(joker_assignment, i - length(assigned_hand), nil) do
      nil -> tile
      ret -> ret |> Utils.add_attr(["joker#{i}"])
    end end)
    # make a reverse joker_assignment so we can recover the orig tiles
    # guaranteed to be injective due to the joker#{i} attr we just added
    smt_call_tiles = Enum.concat(smt_calls)
    undo_joker_map = Map.new(joker_assignment, fn
      {i, _tile} when i <= length(smt_hand) -> {Enum.at(assigned_hand, i), Enum.at(smt_hand, i)}
      {i, _tile} -> {Enum.at(assigned_calls, i), Enum.at(smt_call_tiles, i - length(smt_hand))}
    end)
    # restrict aliases to be exactly the joker assignment
    tile_behavior = TileBehavior.from_joker_assignment(tile_behavior, smt_hand ++ smt_call_tiles, joker_assignment)

    # check if the win definition ever mentions offsets of at least 10
    # e.g. [["exhaustive", [[[0, 0]], 1], [[[0, 10, 20], [0, 1, 2], [0, 0, 0]], 4]]]
    use_kontsu_knitted =
      for win_definition <- win_definitions,
          [groups, _count] <- win_definition,
          group <- groups,
          is_list(group),
          offset <- group,
          is_number(offset),
          offset >= 10,
          reduce: false do
        _ -> true
      end

    # separate sets in this hand
    # (very slow if jokers exist at all...)
    {winning_tile, input_hand} = List.pop_at(assigned_hand, -1)
    separated_hands = [input_hand ++ [winning_tile]]
    |> prepend_group_all(calls, [0, 0, 0, 1, 1, 1, 2, 2, 2], win_definitions, tile_behavior)
    |> prepend_group_all(calls, [0, 0, 1, 1, 2, 2], win_definitions, tile_behavior) # TODO not correct for 7 pair hands
    |> prepend_group_all(calls, [0, 1, 2], win_definitions, tile_behavior)
    |> prepend_group_all(calls, [0, 0, 0], win_definitions, tile_behavior)
    separated_hands = if use_kontsu_knitted do
      separated_hands
      |> prepend_group_all(calls, [0, 10, 20], win_definitions, tile_behavior)
      |> prepend_group_all(calls, [0, 11, 21], win_definitions, tile_behavior)
    else
      separated_hands
      |> prepend_group_all(calls, [0, 0], win_definitions, tile_behavior)
    end
    # result should look like [shuntsu, koutsu, kontsu, toitsu, ungrouped] with each set separated by :separator
    # we could return that, but here we rearrange the order of those groups
    #   to be as close to the original hand as possible

    # take the first hand
    separated_hand = Enum.at(separated_hands, 0, input_hand)
    # delete last instance of winning tile
    |> Enum.reverse()
    |> List.delete(winning_tile)
    |> Enum.reverse()
    groups = Utils.split_on(separated_hand, :separator)
    |> Enum.map(&Utils.sort_tiles/1)
    {groups, [ungrouped]} = Enum.split(groups, -1)
    num_sets = length(groups) + length(calls)
    ordered_hand = Utils.sort_tiles(assigned_hand -- ungrouped, joker_assignment)
    {separated_hand, _leftover_groups, leftover_tiles} =
      for _ <- 1..num_sets//1, reduce: {[], groups, ordered_hand} do
        {result, groups, [tile | hand]} ->
          case Enum.find_index(groups, &Enum.at(&1, 0) == tile) do
            nil -> {result, groups, hand}
            ix  ->
              {group, groups} = List.pop_at(groups, ix)
              {[group | result], groups, [tile | hand] -- group}
          end
        acc -> acc
      end
    # append the ungrouped part
    # then replace the resulting spacing markers with actual spaces
    separated_hand = [
      Utils.sort_tiles(leftover_tiles -- [winning_tile], joker_assignment),
      Utils.sort_tiles(ungrouped, joker_assignment)
      | separated_hand
    ]
    |> Enum.reverse()
    |> Enum.reject(&Enum.empty?/1)
    |> Enum.intersperse([:"7x"])
    |> Enum.concat()
    # then use the reverse joker mapping, to get the original jokers in this rearrangement
    |> Enum.map(&Map.get(undo_joker_map, &1, &1))

    separated_hand
  end

  def get_match_length(match_definitions) do
    for match_definition <- match_definitions do
      for match_definition_elem <- match_definition do
        case match_definition_elem do
          [groups, num] when num > 0 -> num * Enum.max(Enum.map(groups, fn group ->
            group
            |> List.wrap()
            |> List.flatten()
            |> Enum.reject(& &1 in MatchOld.group_keywords())
            |> length()
          end))
          _ -> 0
        end
      end |> Enum.sum()
    end |> Enum.max()
  end

end
