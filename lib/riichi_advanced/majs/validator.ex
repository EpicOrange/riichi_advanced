defmodule RiichiAdvanced.ValidatorStrings do  
  defmacro __using__(_) do
    quote do
      @unops [:-, "round_up", "round_down", "round"]
      @binops [:+, :-, :*, :/, :**, :=, "round_up", "round_down", "round", "floor_div", "mod", "min", "max"]
      # "atan2", "copysign", "drem", "fdim", "fmax", "fmin", "fmod", "frexp", "hypot", "jn", "ldexp",
      # "modf", "nextafter", "nexttoward", "pow", "remainder", "scalb", "scalbln", "yn"
      @allowed_actions [
        # normal actions
        "pause", "noop", "print", "print_status", "print_counters", "print_responsibilities", "print_context", "print_hand", "print_discards", "print_tags", "print_txns", "push_message", "push_system_message", "push_message_hline", "add_rule", "update_rule", "move_rule", "delete_rule", "add_rule_tab", "delete_rule_tab", "rename_rule_tab", "run", "play_tile", "draw", "draw_aside", "call", "self_call", "upgrade_call", "flower", "trigger_custom_call", "draft_saki_card", "reverse_turn_order", "advance_turn", "change_turn", "win_by_discard", "win_by_call", "win_by_draw", "win_by_second_visible_discard", "ryuukyoku", "abortive_draw", "set_status", "unset_status", "set_status_all", "unset_status_all", "set_counter", "set_counter_all", "set_counter_for", "add_counter", "subtract_counter", "multiply_counter", "divide_counter", "big_text", "pause", "sort_hand", "reveal_tile", "add_score", "subtract_score", "put_down_riichi_stick", "take_back_riichi_stick", "bet_points", "add_to_pot", "subtract_from_pot", "add_honba", "subtract_honba", "reveal_hand", "conceal_hand", "reveal_other_hands", "conceal_other_hands", "discard_draw", "press_button", "press_first_call_button", "when", "unless", "ite", "as", "when_anyone", "when_everyone", "when_others", "mark", "move_tiles", "swap_tiles", "copy_tiles", "delete_tiles", "swap_marked_calls", "swap_out_joker", "extend_live_wall_with_marked", "extend_dead_wall_with_marked", "pon_marked_discard", "flip_marked_discard_facedown", "clear_marking", "set_tile_alias", "set_tile_alias_all", "save_tile_behavior", "load_tile_behavior", "clear_tile_aliases", "set_tile_ordering", "set_tile_ordering_all", "set_suit_ordering", "set_suit_ordering_all", "add_attr", "remove_attr", "add_attr_first_tile", "add_attr_tagged", "remove_attr_hand", "remove_attr_tagged", "remove_attr_all", "tag_tiles", "tag_tiles_aliases", "tag_dora", "untag_tiles", "untag", "convert_last_discard", "flip_last_discard_faceup", "flip_own_calls_faceup", "flip_all_calls_faceup", "flip_first_visible_discard_facedown", "flip_aside_facedown", "draw_from_aside", "charleston_left", "charleston_across", "charleston_right", "shift_tile_to_dead_wall", "resume_deferred_actions", "cancel_deferred_actions", "recalculate_buttons", "recalculate_playables", "draw_last_discard", "scry", "scry_all", "scry_named_tiles", "clear_scry", "choose_yaku", "disable_saki_card", "enable_saki_card", "save_revealed_tiles", "load_revealed_tiles", "merge_draw", "pass_draws", "saki_start", "register_last_discard", "enable_auto_button", "modify_winner", "modify_payout", "set_scoring_header", "make_responsible_for", "clear_responsibilities", "change_dealership", "end_game", "replace_winning_hand_jokers", "clear_player_cache",
        # minipoints actions
        "put_calls_in_hand", "put_winning_tile_in_hand", "remove_attrs", "add", "prune", "convert_calls", "remove_calls", "remove_winning_groups", "remove_groups", "retain_empty_hands", "round_up", "take_maximum", "add_original_hand", "print", "count",
        # internal actions
        "_counter_assignment",
      ]
      @allowed_conditions ["not", "true", "false", "equals", "print", "print_status", "print_counters", "print_context", "print_hand", "print_discards", "print_tags", "print_txns", "our_turn", "our_turn_is_next", "our_turn_is_prev", "game_start", "no_discards_yet", "no_calls_yet", "last_call_is", "kamicha_discarded", "toimen_discarded", "shimocha_discarded", "anyone_just_discarded", "someone_else_just_discarded", "just_discarded", "anyone_just_called", "someone_else_just_called", "just_called", "just_self_called", "call_available", "self_call_available", "can_upgrade_call", "has_draw", "has_aside", "has_calls", "has_call_named", "has_no_call_named", "won", "won_by_call", "won_by_draw", "won_by_discard", "ended_by_exhaustive_draw", "ended_by_abortive_draw", "has_yaku", "has_yaku_with_hand", "has_yaku_with_discard", "has_yaku_with_call", "has_declared_yaku_with_hand", "has_declared_yaku_with_discard", "has_declared_yaku_with_call", "tiles_match", "last_discard_matches", "last_called_tile_matches", "needed_for_hand", "is_drawn_tile", "status", "status_missing", "discarder_status", "callee_status", "caller_status", "shimocha_status", "toimen_status", "kamicha_status", "others_status", "anyone_status", "everyone_status", "buttons_include", "buttons_exclude", "tile_drawn", "tile_not_drawn", "tile_revealed", "tile_not_revealed", "no_tiles_remaining", "tiles_remaining", "next_draw_possible", "has_score", "has_score_below", "round_wind_is", "seat_is", "hand_tile_count", "hand_unique_tile_count", "aside_tile_count", "hand_dora_count", "winning_dora_count", "winning_reverse_dora_count", "match", "winning_hand_consists_of", "winning_hand_not_tile_consists_of", "all_saki_cards_drafted", "has_existing_yaku", "has_no_yaku", "has_points", "placement", "last_discard_matches_existing", "called_tile_matches_any_discard", "last_discard_exists", "visible_discard_exists", "second_last_visible_discard_exists", "call_would_change_waits", "call_changes_waits", "wait_count_at_least", "wait_count_at_most", "call_contains", "called_tile_contains", "call_choice_contains", "tag_exists", "tagged", "dora_tagged", "has_attr", "has_hell_wait", "all_waits_are_in_hand", "third_row_discard", "tiles_in_hand", "anyone", "dice_equals", "die1_equals", "die2_equals", "counter_equals", "counter_at_least", "counter_at_most", "counter_more_than", "counter_less_than", "amount_equals", "amount_at_least", "amount_at_most", "amount_more_than", "amount_less_than", "genbutsu_shimocha", "genbutsu_toimen", "genbutsu_kamicha", "dealt_in_last_round", "wall_is_here", "dead_wall_ends_here", "bet_at_least", "is_winner", "shimocha_exists", "toimen_exists", "kamicha_exists", "hand_length_at_least", "current_turn_is", "hand_is_dead", "all_calls_deaden_hand", "is_ai", "num_players", "can_discard_after_call", "minipoints_equals", "minipoints_at_least", "minipoints_at_most", "rule_exists", "is_responsible_for", "yaku_exists", "all_last", "is_atozuke"]
      @allowed_events ["after_call", "after_charleston", "after_discard_passed", "after_draw", "after_initialization", "after_saki_start", "after_scoring", "after_start", "after_turn_change", "after_win", "before_abortive_draw", "before_call", "before_conclusion", "before_continue", "before_exhaustive_draw", "before_scoring", "before_start", "before_turn_change", "before_win", "on_no_valid_tiles"]
    end
  end
end 

defmodule RiichiAdvanced.Validator do
  alias RiichiAdvanced.Utils
  use RiichiAdvanced.ValidatorStrings

  def sanitize_string(str) when is_binary(str), do: String.replace(str, "\\(", "\\\\(") # disallow any string interpolation

  # all of json, but don't allow null, true, or false
  def validate_json(nil), do: {:ok, nil}
  def validate_json(true), do: {:ok, true}
  def validate_json(false), do: {:ok, false}
  def validate_json(ast) when is_number(ast), do: {:ok, ast}
  def validate_json({:-, _pos, [value]}) when is_number(value), do: {:ok, -value} # negative literals
  def validate_json(ast) when is_binary(ast), do: {:ok, sanitize_string(ast)}
  def validate_json(ast) when is_list(ast), do: ast |> Enum.map(&validate_json(&1)) |> Utils.sequence()
  def validate_json({:+, _, [{:@, _, [{name, _, nil}]}]}) when is_binary(name), do: validate_constant(sanitize_string(name), true)
  def validate_json({:@, _, [{name, _, nil}]}) when is_binary(name), do: validate_constant(sanitize_string(name))
  def validate_json({:!, _, [{name, _, nil}]}) when is_binary(name), do: validate_variable(sanitize_string(name))
  def validate_json({op, _,} = ast) when op in @unops, do: validate_variable_value(ast)
  def validate_json({op, _, _} = ast) when op in @binops, do: validate_variable_value(ast)
  # def validate_json(%RiichiAdvanced.Compiler.Constant{name: name}), do: validate_constant(sanitize_string(name))
  # def validate_json(%RiichiAdvanced.Compiler.Variable{name: name}), do: validate_variable(sanitize_string(name))
  # def validate_json(ast) when is_map(ast), do: validate_map(ast) # this matches structs...
  def validate_json({:%{}, [], []}), do: {:ok, []}
  def validate_json({:%{}, _pos, contents}), do: validate_map(contents)
  def validate_json(not_json) do
    # IO.inspect(Process.info(self(), :current_stacktrace))
    {:error, "invalid JSON: #{inspect(not_json)}"}
  end

  # variable values can only be expressions, booleans, strings, or variables (not JSON)
  def validate_variable_value(ast) when is_boolean(ast) or is_number(ast) or is_binary(ast), do: {:ok, ast}
  def validate_variable_value({:!, _, [{name, _, nil}]}), do: validate_variable(name)
  def validate_variable_value({op, _, [r]}) when op in @unops, do: validate_unop(op, r)
  def validate_variable_value({op, _, [l, r]}) when op in @binops, do: validate_binop(op, l, r)
  def validate_variable_value({amount, _, nil}) when is_binary(amount), do: {:ok, sanitize_string(amount)}
  def validate_variable_value(ast), do: {:error, "non-numeric node in variable_value: #{inspect(ast)}"}
  def validate_unop(op, r) when op in @unops do
    with {:ok, r} <- validate_variable_value(r) do
      {:ok, %RiichiAdvanced.Compiler.Expression{op: op, l: nil, r: r}}
    end
  end
  def validate_binop(op, l, r) when op in @binops do
    with {:ok, l} <- validate_variable_value(l),
         {:ok, r} <- validate_variable_value(r) do
      {:ok, %RiichiAdvanced.Compiler.Expression{op: op, l: l, r: r}}
    end
  end

  def validate_map(map) do
    validated_map = map
    |> Enum.map(fn {key, val} ->
      if is_binary(key) do
        case {validate_json(key), validate_json(val)} do
          {{:ok, key}, {:ok, val}} -> {:ok, {key, val}}
          {{:error, msg}, _}       -> {:error, "invalid JSON key: " <> msg}
          {_, {:error, msg}}       -> {:error, "invalid JSON value: " <> msg}
        end
      else {:error, "non-string JSON key: #{inspect(key)}"} end
    end)
    |> Utils.sequence()
    with {:ok, validated_map} <- validated_map do
      {:ok, Map.new(validated_map)}
    end
  end

  def validate_condition_name(name) when is_binary(name) do
    negated = is_binary(name) and String.starts_with?(name, "not_")
    base_name = if negated do String.replace_leading(name, "not_", "") else name end
    base_name in @allowed_conditions
  end
  def validate_condition_name(%RiichiAdvanced.Compiler.Constant{}), do: true
  def validate_condition_name(%RiichiAdvanced.Compiler.Variable{}), do: true
  def validate_condition_name(_name), do: false

  def validate_action_name(name) when is_binary(name) do
    negated = is_binary(name) and String.starts_with?(name, "uninterruptible_")
    base_name = if negated do String.replace_leading(name, "uninterruptible_", "") else name end
    base_name in @allowed_actions or String.starts_with?(name, "@")
  end
  def validate_action_name(_name), do: false

  def validate_event_name(name) when is_binary(name) do
    name in @allowed_events
  end
  def validate_event_name(_name), do: false

  @valid_path_regex ~r/^(\.[a-zA-Z0-9_]+|\[-?[0-9]+\]|\["[a-zA-Z0-9_ ]+"\])*(\[-?[0-9]+(,\s*-?[0-9]+)*\]|\["[a-zA-Z0-9_ ]+"(,\s*"[a-zA-Z0-9_ ]+")*\])?(\.[a-zA-Z0-9_]+|\[-?[0-9]+\]|\["[a-zA-Z0-9_ ]+"\])*$/
  def validate_json_path(path) when is_binary(path) do
    path = if String.starts_with?(path, ".") do path else "." <> path end
    if path == "." or Regex.match?(@valid_path_regex, path) do
      {:ok, path}
    else
      {:error, "got invalid path #{inspect(path)}"}
    end
  end
  def validate_json_path(path), do: {:error, "got non-string path #{inspect(path)}"}

  def get_parent_path(path) when is_binary(path) do
    path = Regex.scan(~r/(\.[^.\[\]]+|\[[^\]]+\])/, path)
    |> Enum.map(fn [match | _captures] -> match end)
    |> Enum.drop(-1)
    |> Enum.join("")
    {:ok, if String.starts_with?(path, ".") do path else "." <> path end}
  end
  def get_parent_path(path), do: {:error, "got non-string path #{inspect(path)}"}

  @valid_constant_regex ~r/^[a-z_][a-z0-9_]*$/
  def validate_constant(name, splatted \\ false)
  def validate_constant(name, splatted) when is_binary(name) do
    if Regex.match?(@valid_constant_regex, name) do
      {:ok, %RiichiAdvanced.Compiler.Constant{name: if splatted do "splat$" else "" end <> name}}
    else
      IO.inspect(Process.info(self(), :current_stacktrace))
      {:error, "invalid constant name: #{inspect(name)}"}
    end
  end
  def validate_constant(name, _splatted), do: {:error, "non-string constant name: #{inspect(name)}"}

  @valid_variable_regex ~r/^[a-z_][a-z0-9_]*$/
  @jq_keywords ~w"true false null and or not if then elif else end as def try catch label import include reduce foreach"
  def validate_variable(name) when is_binary(name) do
    if Regex.match?(@valid_variable_regex, name) and name not in @jq_keywords do
      {:ok, %RiichiAdvanced.Compiler.Variable{name: name}}
    else
      {:error, "invalid variable name: #{inspect(name)}"}
    end
  end
  def validate_variable(name), do: {:error, "non-string variable name: #{inspect(name)}"}

  @tile_specs ~w"any same not_same manzu pinzu souzu star jihai dragon wind terminal yaochuuhai tanyaohai flower joker flower_or_joker 1 2 3 4 5 6 7 8 9 10 tedashi tsumogiri dora kuikae"
  def validate_tile_spec(tile_spec) when is_binary(tile_spec) do
    negated = String.starts_with?(tile_spec, "not_")
    tile_spec = if negated do String.replace_leading(tile_spec, "not_", "") else tile_spec end
    if tile_spec in @tile_specs or Utils.is_tile(tile_spec) do
      {:ok, tile_spec}
    else
      {:error, "invalid tile spec: #{inspect(tile_spec)}"}
    end
  end
  def validate_tile_spec(tile_spec), do: {:error, "non-string tile spec: #{inspect(tile_spec)}"}

  @valid_ruleset_name_regex ~r/^[a-z0-9_]+$/
  def validate_ruleset_name(name) when is_binary(name) do
    if Regex.match?(@valid_ruleset_name_regex, name) do
      {:ok, name}
    else
      {:error, "invalid ruleset name: #{inspect(name)}"}
    end
  end
  def validate_ruleset_name(name), do: {:error, "non-string ruleset name: #{inspect(name)}"}

  @valid_lib_regex ~r/^[a-z_][a-z0-9_\/]*$/
  def validate_lib(name) when is_binary(name) do
    if Regex.match?(@valid_lib_regex, name) do
      {:ok, "lib/" <> name}
    else
      {:error, "invalid lib name: #{inspect(name)}"}
    end
  end
  def validate_lib(name), do: {:error, "non-string lib name: #{inspect(name)}"}

  # only booleans, numbers, strings, or other variables
  def validate_variable_value(_name, true), do: {:ok, true}
  def validate_variable_value(_name, false), do: {:ok, false}
  def validate_variable_value(_name, value) when is_number(value), do: {:ok, value}
  def validate_variable_value(_name, value) when is_binary(value), do: {:ok, sanitize_string(value)}
  def validate_variable_value(_name, {:!, _, [{name, _, nil}]}) when is_binary(name), do: validate_variable(sanitize_string(name))
  def validate_variable_value(_name, %RiichiAdvanced.Compiler.Variable{name: name}), do: validate_variable(sanitize_string(name))
  def validate_variable_value(name, value) do
    # IO.inspect(Process.info(self(), :current_stacktrace))
    {:error, "expected `default #{name}, (default)` to set as default a boolean, number, string, or variable, instead got: #{inspect(value)}"}
  end

  def is_variable?(%RiichiAdvanced.Compiler.Variable{}), do: true
  def is_variable?(_), do: false

  def is_constexpr?(v) when is_boolean(v) or is_number(v) or is_binary(v), do: true
  def is_constexpr?(%RiichiAdvanced.Compiler.Variable{}), do: true
  def is_constexpr?(%RiichiAdvanced.Compiler.Expression{op: op, l: nil, r: r}) when op in @unops, do: is_constexpr?(r)
  def is_constexpr?(%RiichiAdvanced.Compiler.Expression{op: op, l: l, r: r}) when op in @binops, do: is_constexpr?(r) and is_constexpr?(l)
  def is_constexpr?(_), do: false

end
