
# for encoding tiles with attrs, which are tuples, which Jason doesn't handle unless we do this
defimpl Jason.Encoder, for: Tuple do
  alias RiichiAdvanced.Utils, as: Utils
  
  def encode(data, opts) when is_tuple(data) do
    # :"3p" => "3p"
    # {:"3p", ["_hand"]} => "3p"
    # {"pon", [:"2s", :"0j", {:"2s", ["_discard", "_draw"]}]} => ["pon", ["2s", "0j", "2s"]]
    case data do
      tile when is_atom(tile) -> Jason.Encode.atom(tile, opts)
      {tile, _attrs} when is_atom(tile) -> Jason.Encode.atom(tile, opts)
      {name, call} -> Jason.Encode.list([name, call], opts)
      _ -> Jason.Encode.value(data, opts)
    end
  end
end

defmodule RiichiAdvanced.GameState.Log do
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.GameState.Kyoku, as: Kyoku
  alias RiichiAdvanced.GameState.Rules, as: Rules
  alias RiichiAdvanced.Utils, as: Utils

  defmodule GameEvent do
    defstruct [
      seat: nil,
      event_type: nil,
      params: %{}
    ]
  end

  def init_log(state) do
    Map.put(state, :log_state, %{kyokus: []})
    |> initialize_new_round()
  end

  def initialize_new_round(state) do
    log_state = state.log_state
    |> Map.put(:log, [])
    |> Map.put(:calls, Map.new(state.players, fn {seat, _player} -> {seat, nil} end))
    Map.put(state, :log_state, log_state)
  end

  def to_seat(seat) do
    case seat do
      :east  -> 0
      :south -> 1
      :west  -> 2
      :north -> 3
      _      -> nil
    end
  end

  def from_seat(seat) do
    case seat do
      0 -> :east
      1 -> :south
      2 -> :west
      3 -> :north
      _ -> nil
    end
  end

  def log(state, seat, event_type, params) do
    if Debug.debug_log() do IO.inspect({seat, event_type, params}, label: "Logging #{length(state.log_state.log)} (log)") end
    if seat != nil do
      update_in(state.log_state.log, &[%{ seat: to_seat(seat), event_type: event_type, params: params } | &1])
    else
      update_in(state.log_state.log, &[%{ event_type: event_type, params: params } | &1])
    end
  end

  defp modify_last_draw_discard(state, fun) do
    if Debug.debug_log() do IO.puts("Logging #{length(state.log_state.log)} (modify_last_draw_discard)") end
    ix = Enum.find_index(state.log_state.log, fn event -> event.event_type == :draw or event.event_type == :discard end)
    if ix != nil do
      update_in(state.log_state.log, &List.update_at(&1, ix, fun))
    else state end
  end

  defp modify_last_button_press(state, fun, create_at_seat) do
    if Debug.debug_log() do IO.puts("Logging #{length(state.log_state.log)} (modify_last_button_press)") end
    state = case Enum.at(state.log_state.log, 0) do
      event when (event != nil and event.event_type == :buttons_pressed) ->
        if create_at_seat != nil and Enum.at(event.params.buttons, to_seat(create_at_seat)) != nil do
          log(state, nil, :buttons_pressed, %{buttons: [nil, nil, nil, nil]})
        else state end
      _ -> log(state, nil, :buttons_pressed, %{buttons: [nil, nil, nil, nil]})
    end
    update_in(state.log_state.log, &List.update_at(&1, 0, fun))
  end

  def remove_last_mark_action(state, marking_player, params) do
    seat = to_seat(marking_player)
    if Debug.debug_log() do IO.puts("Logging #{length(state.log_state.log)} (remove_last_mark_action)") end
    ix = Enum.find_index(state.log_state.log, fn event -> event.event_type == :mark && event.seat == seat && event.params == params end)
    if ix != nil do
      update_in(state.log_state.log, &List.delete_at(&1, ix))
    else state end
  end

  def add_call_choices(state, seat, call_name, call_choices) do
    if Debug.debug_log() do IO.inspect({seat, call_name, call_choices}, label: "Logging #{length(state.log_state.log)} (add_call_choices)") end
    possible_calls = for {called_tile, choices} <- call_choices do
      for choice <- choices do
        if state.turn == seat do
          # self call
          %{player: to_seat(seat), type: call_name, tiles: choice ++ [called_tile]}
        else
          %{player: to_seat(seat), type: call_name, tiles: choice}
        end
      end
    end |> Enum.concat() |> Enum.uniq()
    modify_last_draw_discard(state, fn event -> %{ event | params: Map.update(event.params, :possible_calls, possible_calls, &Enum.uniq(&1 ++ possible_calls)) } end)
  end

  # def add_possible_calls(state) do
  #   possible_calls = for {seat, player} <- state.players do
  #     for {name, {:call, choices}} <- player.button_choices do
  #       for choice <- Map.values(choices) |> Enum.concat() do
  #         %{player: to_seat(seat), type: name, tiles: choice}
  #       end
  #     end |> Enum.concat()
  #   end |> Enum.concat()
  #   modify_last_draw_discard(state, fn event -> %{ event | params: Map.put(event.params, :possible_calls, possible_calls) } end)
  # end

  def add_call(state, seat, call_name, call_choice, called_tile) do
    tiles = call_choice ++ if called_tile != nil do [called_tile] else [] end
    call = %{player: to_seat(seat), type: call_name, tiles: tiles}
    modify_last_draw_discard(state, fn event -> %{ event | params: Map.put(event.params, :call, call) } end)
  end

  def add_button_press(state, seat, button_name, data \\ %{}) do
    modify_last_button_press(state, fn event -> %{ event | params: Map.update!(event.params, :buttons, &List.replace_at(&1, to_seat(seat), Map.merge(%{button: button_name}, data))) } end, seat)
  end

  # def add_button_data(state, seat, data) do
  #   modify_last_button_press(state, fn event -> %{ event | params: Map.update!(event.params, :buttons, &List.update_at(&1, to_seat(seat), fn m -> Map.merge(m, data) end)) } end, nil)
  # end

  # def remove_button_press(state, seat) do
  #   modify_last_button_press(state, fn event -> %{ event | params: Map.update!(event.params, :buttons, &List.replace_at(&1, to_seat(seat), nil)) } end, nil)
  # end

  # def encode_marking(marking) do
  #   # [
  #   #   done: true,
  #   #   hand: %{
  #   #     needed: 3,
  #   #     restrictions: ["self"],
  #   #     marked: [{:"9s", :east, 12}, {:"7s", :east, 11}, {:"2s", :east, 10}]
  #   #   }
  #   # ]
  #   for {kw, val} <- marking do
  #     if kw in Marking.special_keys() do
  #       [Atom.to_string(kw), val]
  #     else
  #       val = Map.update!(val, :marked, &Enum.map(&1, fn {t, s, i} -> [t, Atom.to_string(s), i] end))
  #       |> Map.new(fn {k, v} -> {Atom.to_string(k), v} end)
  #       [Atom.to_string(kw), val]
  #     end
  #   end
  # end

  # def decode_marking(marking) do
  #   # [
  #   #   ["done", true],
  #   #   ["hand", %{
  #   #     "marked" => [["9s", "east", 12], ["7s", "east", 11], ["5s", "east", 10]],
  #   #     "needed" => 3,
  #   #     "restrictions" => ["self"]
  #   #   }]
  #   # ]
  #   for [kw, val] <- marking do
  #     if kw in Enum.map(Marking.special_keys(), &Atom.to_string/1) do
  #       {String.to_existing_atom(kw), val}
  #     else
  #       val = Map.new(val, fn {k, v} -> {String.to_existing_atom(k), v} end)
  #       val = case kw do
  #         "hand" -> Map.update!(val, :marked, &Enum.map(&1, fn [t, s, i] -> {Utils.to_tile(t), String.to_existing_atom(s), i} end))
  #         "calls" -> Map.update!(val, :marked, &Enum.map(&1, fn [[name, call], s, i] -> {{name, Enum.map(call, fn t -> Utils.to_tile(t) end)}, String.to_existing_atom(s), i} end))
  #       end
  #       {String.to_existing_atom(kw), val}
  #     end
  #   end
  # end

  def finalize_kyoku(state) do
    score_rules = Rules.get(state.rules_ref, "score_calculation", %{})
    existing_kyoku = case state.log_state.kyokus do
      [] -> nil
      [kyoku | _kyokus] -> if kyoku.kyoku == state.kyoku and kyoku.honba == state.honba do kyoku else nil end
    end
    kyoku = %{
      index: if existing_kyoku != nil do existing_kyoku.index else length(state.log_state.kyokus) end,
      players: Enum.map(state.available_seats, fn dir -> %{
        points: state.players[dir].start_score,
        haipai: state.haipai[dir]
        # don't save nicknames, since those are user-supplied
        # and we don't want to write unsanitized user input to disk
      } end),
      kyoku: state.kyoku,
      honba: if Rules.get(state.rules_ref, "display_riichi_sticks", false) do state.honba else 0 end,
      riichi_sticks: if Rules.get(state.rules_ref, "display_riichi_sticks", false) do Integer.floor_div(state.pot, Map.get(score_rules, "riichi_value", 1)) else 0 end,
      doras: for i <- -6..-14//-2 do Enum.at(state.dead_wall, i) end |> Enum.filter(& &1 != nil),
      uras: for i <- -5..-14//-2 do Enum.at(state.dead_wall, i) end |> Enum.filter(& &1 != nil),
      kan_tiles: [-2, -1, -4, -3] |> Enum.map(&Enum.at(state.dead_wall, &1)) |> Enum.reject(&is_nil/1),
      wall: state.wall |> Enum.drop(length(state.available_seats) * Rules.get(state.rules_ref, "starting_tiles", 0)),
      die1: state.dice |> Enum.at(0),
      die2: state.dice |> Enum.at(1),
      events: state.log_state.log
        |> Enum.reverse()
        |> Enum.with_index()
        |> Enum.map(&format_event/1),
      result: for {seat, winner} <- state.winners do
        hand = state.players[seat].hand ++ Enum.flat_map(state.players[seat].calls, &Utils.call_to_tiles/1) ++ [winner.winning_tile]
        %{
          seat: to_seat(seat),
          pao: to_seat(winner.player.responsibilities |> Map.keys() |> Enum.at(0)), # TODO this is not a thing anymore
          won_from: if winner.win_source == :draw do nil else to_seat(state.turn) end,
          hand: Utils.strip_attrs(hand),
          tile: winner.winning_tile,
          yaku: Enum.map(winner.yaku, fn {name, value} -> [name, value] end),
          yakuman: Enum.map(Map.get(winner, :yakuman, []), fn {name, value} -> [name, value] end),
          han: winner.points,
          fu: Map.get(winner, :minipoints, 0),
          yakuman_mult: Map.get(winner, :yakuman_mult, 0),
          points: winner.score,
          delta_points: Enum.map(state.available_seats, fn dir -> state.delta_scores[dir] end),
        }
      end
    }
    update_in(state.log_state.kyokus, fn
      [_ | kyokus] when existing_kyoku != nil -> [kyoku | kyokus]
      kyokus -> [kyoku | kyokus]
    end)
  end

  # output functions

  defp format_event({event, ix}) do
    ret = if Map.has_key?(event, :seat) do
      %{index: ix, player: event.seat, type: event.event_type}
    else
      %{index: ix, type: event.event_type}
    end
    Map.merge(ret, event.params)
  end

  def output(state) do
    state = finalize_kyoku(state)
    final_state = if state.visible_screen != :game_end do Kyoku.finalize_game(state, true) else state end
    out = %{
      ver: "v1",
      ref: state.ref,
      players: Enum.map(state.players, fn {seat, player} -> %{
        name: if player.nickname == nil do Atom.to_string(seat) else player.nickname end,
        score: player.score,
        payout: final_state.players[seat].score
      } end),
      rules: %{
        ruleset: state.ruleset,
        ruleset_json: "",
        mods: state.mods,
        config: state.config
      },
      kyokus: Enum.reverse(state.log_state.kyokus)
    }
    out = if state.ruleset == "custom" do
      put_in(out.rules.ruleset_json, Rules.get(state.rules_ref, :ruleset_json))
    else out end
    Jason.encode!(out)
  end

  def output_to_file(state) do
    output_json = output(state)
    priv_path = Application.get_env(:riichi_advanced, :priv_dir, Application.app_dir(:riichi_advanced, "priv"))
    |> Path.join("static/logs/#{state.ref}.json")
    File.write!(priv_path, output_json)

    # also write to the _build priv dir
    build_priv_path = Application.app_dir(:riichi_advanced, "/priv/static/logs/#{state.ref}.json")
    if build_priv_path != priv_path do
      File.write!(build_priv_path, output_json)
    end
  end

end
