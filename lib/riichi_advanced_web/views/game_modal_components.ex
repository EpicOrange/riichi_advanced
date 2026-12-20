defmodule RiichiAdvancedWeb.GameModalComponents do
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Conditions
  alias RiichiAdvanced.GameState.Payment
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.Match
  alias RiichiAdvanced.Riichi
  alias RiichiAdvanced.Utils
  import Phoenix.LiveView
  import RiichiAdvancedWeb.Translations
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  use Nebulex.Caching

  defmodule YakuHoverInfo do
    defstruct [
      display_name: "",
      desc: "",
      value: [],
      desc_vars: %{},
      hand_ixs: [],
      call_ixs: [],
      targets: [],
      split_defns: [],
    ]
  end

  # TODO is it possible to not push diffs when a window is inactive?
  # can't just use :if because we want to have an opacity transition in (but not out)
  # or maybe we can have that transition when it instantiates?

  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :timer, :any, required: true
  attr :waiting_on_timer, :any, required: true
  attr :visible_screen, :any, required: true
  attr :winner, :any, required: true
  attr :yaku_hover_info, :any, required: true
  def win_window(assigns) do
    ~H"""
    <div class={["game-modal-container", @visible_screen != :winner && "inactive"]}>
      <div class="game-modal game-modal-hide">
        <%= if @winner != nil and Map.has_key?(@winner, :yaku) and @winner.yaku != nil do %>
          <div class="winning-hand-container">
            <div class="hand winning-hand">
              <div class={Utils.get_tile_class(tile, i, assigns)} :for={{tile, i} <- Enum.with_index(@winner.arranged_hand)}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
              <%= for {name, call, i, _j} <- process_calls(@winner.arranged_calls, length(@winner.arranged_hand)) do %>
                <div class={["call", (name == "_flowers" and length(call) > 3) && "winning-flowers"]}>
                  <div class="flower-count" :if={name == "_flowers" and length(call) > 3}>&#215;<%= length(call) %></div>
                  <div class={Utils.get_tile_class(tile, i, assigns)} :for={tile <- call}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                </div>
              <% end %>
              <div class="winning-tile-container call">
                <div class={Utils.get_tile_class(@winner.winning_tile, nil, assigns, ["winning-tile"])}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(@winner.winning_tile) %></div>
                <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
              </div>
            </div>
            <div class="hand winning-hand separated-hand">
              <%= for {tile, i} <- index_separated_hand(@winner.separated_hand) do %>
                <%= if Utils.has_attr?(tile, ["am_winning_tile"]) do %>
                  <div class="winning-tile-container">
                    <div class={Utils.get_tile_class(tile, i, assigns, [@yaku_hover_info && i in @yaku_hover_info.hand_ixs && "inactive"])}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                    <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
                  </div>
                <% else %>
                  <div class={Utils.get_tile_class(tile, i, assigns, [@yaku_hover_info && i in @yaku_hover_info.hand_ixs && "inactive"])}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                <% end %>
              <% end %>
              <%= for {name, call, i, j} <- process_calls(@winner.separated_calls, length(@winner.arranged_hand)) do %>
                <div class={["call", (name == "_flowers" and length(call) > 3) && "winning-flowers"]}>
                  <div class="flower-count" :if={name == "_flowers" and length(call) > 3}>&#215;<%= length(call) %></div>
                  <div class={Utils.get_tile_class(tile, i, assigns, [@yaku_hover_info && (i in @yaku_hover_info.call_ixs or j+k in @yaku_hover_info.hand_ixs) && "inactive"])} :for={{tile, k} <- Enum.with_index(call)}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                </div>
              <% end %>
              <%= if not Enum.any?(@winner.separated_hand, &Utils.has_attr?(&1, ["am_winning_tile"])) do %>
                <% i = length(@winner.arranged_hand) + Enum.sum(Enum.map(@winner.arranged_calls, fn {_name, call} -> length(call) end)) %>
                <div class="winning-tile-container call">
                  <div class={Utils.get_tile_class(@winner.winning_tile, i, assigns, ["winning-tile", @yaku_hover_info && i in @yaku_hover_info.hand_ixs && "inactive"])}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(@winner.winning_tile) %></div>
                  <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
                </div>
              <% end %>
            </div>
          </div>
          <div class="yakus">
            <%= for {name, points} <- @winner.yaku do %>
              <div class="yaku" phx-hover="yaku_hover" phx-hover-off="yaku_hover_off" phx-value-name={name}>
                <% translated_name = dt(@lang, name) %>
                <div class={["yaku-text", String.length(translated_name) >= 12 && "small", String.length(translated_name) >= 20 && "tiny"]}><%= dt(@lang, name) %></div>
                <div class="han-counter"><%= display_points(@lang, points) %></div>
              </div>
            <% end %>
          </div>
          <%= if @yaku_hover_info != nil and @yaku_hover_info.desc != "" do %>
            <div class="rules-popover-container small">
              <div class="rules-popover">
                <div class={["rules-popover-rule", "full-width"]}>
                  <div class="rules-popover-title"><%= dt(@lang, @yaku_hover_info.display_name, @yaku_hover_info.desc_vars) %></div>
                  <div class="rules-popover-text"><%= Phoenix.HTML.raw Enum.map_join(@yaku_hover_info.desc, "\n", &dt(@lang, &1, @yaku_hover_info.desc_vars)) %></div>
                </div>
              </div>
            </div>
          <% end %>
          <div class="score-display">
            <%= if Map.has_key?(@winner, :total_points) do %>
              <%= for [amt, type] <- Enum.chunk_every(Enum.take(@winner.total_points, 4), 2) do %>
                <div class="total-points-display"><%= Utils.try_integer(amt) %> <%= dt(@lang, type) %></div>
              <% end %>
            <% else %>
              <div class="total-points-display"><%= Utils.try_integer(@winner.points) %> <%= dt(@lang, @winner.point_name) %></div>
            <% end %>
            <div class="total-points-display" :if={@winner.right_display != nil}><%= @winner.right_display %> <%= dt(@lang, @winner.right_display_name) %></div>
            <div class={["total-score-display", String.length("#{@winner.score} #{@winner.score_denomination}") >= 12 && "small"]}><%= @winner.displayed_score %> <%= dt(@lang, @winner.score_denomination) %></div>
            <div class={["total-score-name-display", String.length("#{@winner.score_name}") >= 12 && "small"]} :if={Map.has_key?(@winner, :score_name) and @winner.score_name != nil}><%= dt(@lang, @winner.score_name) %></div>
          </div>
        <% end %>
      </div>
      <div class="timer" phx-cancellable-click="ready_for_next_round">
        <%= cond do %>
          <% @timer == -1 -> %> <%= dt(@lang, "Dismiss") %>
          <% @waiting_on_timer -> %> <%= dt(@lang, "Waiting... ") %> (<%= @timer %>)
          <% true -> %> <%= dt(@lang, "Skip") %> (<%= @timer %>)
        <% end %>
      </div>
    </div>
    """
  end

  defp display_points(lang, points) do
    if is_list(points) do
      Enum.map_join(points, " ", &"#{if is_number(&1) do &1 else dt(lang, &1) end}")
    else
      Utils.try_integer(round(points * 100) / 100)
    end
  end

  def process_calls(calls, hand_length) do
    # combine all flower calls into one call
    # the UI will display this specially if there are too many flowers
    {flowers, calls} = Enum.split_with(calls, fn {call_name, _call} -> call_name in Riichi.flower_names() end)
    flowers_combined = {"_flowers", Enum.flat_map(flowers, &Utils.call_to_tiles/1)}
    {_, _, ret} = for {name, call} <- [flowers_combined | calls], reduce: {length(calls), hand_length, []} do
      {i, j, acc} -> {i - 1, j + length(call), [{name, call, i, j} | acc]}
    end
    ret
  end

  defp index_separated_hand(hand) do
    {ret, _} = for tile <- hand, reduce: {[], 0} do
      {ret, i} -> {[{tile, i} | ret], if tile != :"7x" do i + 1 else i end}
    end
    Enum.reverse(ret)
  end

  @standard_targets ~w"hand calls winning_tile"
  @decorate cacheable(cache: RiichiAdvanced.Cache.Memo, key: {:get_yaku_hover_info, state, name}, opts: [ttl: :timer.seconds(30)])
  defp get_yaku_hover_info(state, name) do
    yaku_hints = Rules.get(state.rules_ref, :yaku_hints, %YakuHoverInfo{}) |> Map.get(name, nil)
    if yaku_hints != nil do
      seat = Enum.at(state.winner_seats, state.winner_index)
      winner = Map.get(state.winners, seat, nil)
      tile_behavior = winner.player.tile_behavior
      tile_behavior = update_in(tile_behavior.attrs, &MapSet.put(&1, "displayed"))
      score_rules = Rules.get(state.rules_ref, "score_calculation")
      value = Utils.get_from_points_list(yaku_hints.value, score_rules["point_name"])
      value = if value == 0 do Utils.get_from_points_list(yaku_hints.value, score_rules["shuugi_name"]) else value end
      separated_hand = Utils.to_salient_attrs(winner.separated_hand)
      separated_calls = Enum.map(winner.separated_calls, fn {name, call} -> {name, Utils.to_salient_attrs(call)} end)
      winning_tile = Utils.to_salient_attrs(winner.winning_tile)
      # orig_hand is the hand we'll use to look up indices
      orig_hand = Utils.to_salient_attrs(Enum.reject(separated_hand, & &1 == :"7x") ++ [winning_tile])
      orig_calls = separated_calls

      {standard_targets, other_targets} = Enum.split_with(yaku_hints.targets, & &1 in @standard_targets)
      {standard_hand, standard_calls} = for target <- standard_targets, reduce: {[], []} do
        {hand, calls} ->
          case target do
            "hand" -> {hand ++ Enum.reject(separated_hand, & &1 == :"7x"), calls}
            "calls" -> {hand, calls ++ separated_calls}
            "winning_tile" -> {hand ++ [winning_tile], calls}
          end
      end
      {other_hand, other_calls} = Conditions.get_hand_calls_spec(state, winner, other_targets) |> Enum.at(0, {[], []})

      # add "displayed" attribute to all tiles we're displaying
      standard_hand = standard_hand |> Utils.to_salient_attrs() |> Utils.add_attr("displayed")
      standard_calls = standard_calls |> Enum.map(fn {name, call} -> {name, call |> Utils.to_salient_attrs() |> Utils.add_attr("displayed")} end)
      orig_hand = orig_hand |> Utils.to_salient_attrs() |> Utils.add_attr("displayed")
      orig_calls = orig_calls |> Enum.map(fn {name, call} -> {name, call |> Utils.to_salient_attrs() |> Utils.add_attr("displayed")} end)
      {unused_hand, unused_calls} = {orig_hand -- standard_hand, orig_calls -- standard_hand}

      hand = standard_hand ++ other_hand
      calls = standard_calls ++ other_calls
      # {hand, calls} |> IO.inspect(label: "Start", charlists: :as_lists, limit: :infinity)
      # {other_hand, other_calls} |> IO.inspect(label: "Other", charlists: :as_lists, limit: :infinity)
      # {unused_hand, unused_calls} |> IO.inspect(label: "Unused", charlists: :as_lists, limit: :infinity)
      {hand_ixs, call_ixs} = cond do
        value in ~w"dora ura shadow_dora shadow_ura" ->
          indicators = case value do
            "dora" -> Enum.filter(-6..-36//-2, & &1 in state.revealed_tiles) |> Enum.map(&GameState.from_named_tile(state, &1))
            "ura" -> Enum.filter(-5..-35//-2, & &1 in state.revealed_tiles) |> Enum.map(&GameState.from_named_tile(state, &1))
            "shadow_dora" -> Enum.filter(-6..-36//-2, & &1 in state.revealed_tiles) |> Enum.map(&GameState.from_named_tile(state, &1))
            "shadow_ura" -> Enum.filter(-5..-35//-2, & &1 in state.revealed_tiles) |> Enum.map(&GameState.from_named_tile(state, &1))
          end
          |> Enum.reject(&is_nil/1)
          |> Utils.strip_attrs()
          state.revealed_tiles
          dora_tiles = if value in ~w"dora ura" do
            indicator_map = Rules.get(state.rules_ref, :dora_indicators, %{})
            Enum.flat_map(indicators, fn indicator -> Map.get(indicator_map, indicator, []) end)
          else indicators end
          hand_ixs = Enum.with_index(Enum.drop(hand, -1) ++ Enum.flat_map(calls, &Utils.call_to_tiles/1) ++ [winning_tile])
          |> Enum.reject(fn {tile, _i} -> Enum.any?(dora_tiles, &Utils.same_tile(tile, &1, tile_behavior)) end)
          |> Enum.map(fn {_tile, i} -> i end)
          {hand_ixs, []}
        value in ["aka", "ao", "kin"] or name == "Mondeikou" ->
          value = if name == "Mondeikou" do "aka" else value end
          aka_tiles = Rules.get(state.rules_ref, "set_definitions", %{}) |> Map.get(value, []) |> Enum.map(&Utils.to_tile/1)
          hand_ixs = Enum.with_index(Enum.drop(hand, -1) ++ Enum.flat_map(calls, &Utils.call_to_tiles/1) ++ [winning_tile])
          |> Enum.reject(fn {tile, _i} -> Enum.any?(aka_tiles, &Utils.same_tile(tile, &1)) end)
          |> Enum.map(fn {_tile, i} -> i end)
          {hand_ixs, []}
        value == "galaxy_shuugi" ->
          # count tiles with attr "original"
          hand_ixs = Enum.with_index(Enum.drop(hand, -1) ++ Enum.flat_map(calls, &Utils.call_to_tiles/1) ++ [winning_tile])
          |> Enum.reject(fn {tile, _i} -> Utils.has_attr?(tile, "original") end)
          |> Enum.map(fn {_tile, i} -> i end)
          {hand_ixs, []}
        not Enum.empty?(yaku_hints.targets) and not Enum.empty?(yaku_hints.split_defns) ->
          Enum.map(yaku_hints.split_defns, fn {highlight, rest} ->
            # highlight |> IO.inspect(label: "Removing highlight", charlists: :as_lists, limit: :infinity)
            Enum.flat_map(highlight, &Match.remove_match_definition(hand, calls, &1, tile_behavior))
            |> case do
              [] -> nil
              result ->
                if Enum.all?(rest, &is_binary/1) do # all keywords
                  # result |> IO.inspect(label: "Returning result", charlists: :as_lists, limit: :infinity)
                  Enum.at(result, 0)
                else
                  Enum.find(result, fn [remaining_hand | remaining_calls] ->
                    # restore call names in remaining_calls
                    remaining_calls = for call <- remaining_calls do
                      Enum.find(separated_calls, fn {_name, tiles} -> Utils.sort_tiles(tiles) == call end)
                    end
                    |> Enum.reject(&is_nil/1)
                    # [remaining_hand | remaining_calls] |> IO.inspect(label: "Remaining", charlists: :as_lists, limit: :infinity)
                    # rest |> IO.inspect(label: "Matching rest", charlists: :as_lists, limit: :infinity)
                    # try to match rest with the remainder
                    Match.match_hand(remaining_hand, remaining_calls, rest, tile_behavior)
                    # |> IO.inspect(label: "Result", charlists: :as_lists, limit: :infinity)
                  end)
                end
                |> case do
                  nil -> nil
                  [remaining_hand | remaining_calls] ->
                    remaining_hand = remaining_hand ++ unused_hand
                    remaining_calls = remaining_calls ++ unused_calls
                    # {remaining_hand, remaining_calls} |> IO.inspect(label: "Result after removal", charlists: :as_lists, limit: :infinity)

                    # prepare orig_hand and orig_calls for lookup below
                    hand_length = length(orig_hand) + Enum.sum(Enum.map(winner.arranged_calls, fn {_name, call} -> length(call) end))
                    winning_tile = {Enum.at(orig_hand, -1) |> Utils.remove_attr(["discard", "draw", "highlight"]), hand_length - 1}
                    hand = orig_hand |> Enum.with_index() |> Enum.reverse() |> Enum.drop(1)
                    hand = [winning_tile | hand]
                    calls = orig_calls |> Enum.with_index() |> Enum.reverse()

                    # convert into indices into separated hand/calls
                    # {hand, calls} |> IO.inspect(label: "Looking up here", charlists: :as_lists, limit: :infinity)
                    {_, hand_ixs} = for tile <- remaining_hand, reduce: {hand, []} do
                      {hand, ixs} ->
                        case Enum.find_index(hand, fn {tile2, _i} -> tile2 == tile end) do
                          nil -> {hand, ixs}
                          pos ->
                            {{_, ix}, hand} = List.pop_at(hand, pos)
                            {hand, [ix | ixs]}
                        end
                    end
                    {_, call_ixs} = for call <- remaining_calls, reduce: {calls, []} do
                      {calls, ixs} ->
                        case Enum.find_index(calls, fn {{_name, tiles}, _i} -> Utils.sort_tiles(tiles) == call end) do
                          nil -> {calls, ixs}
                          pos ->
                            {{_, ix}, calls} = List.pop_at(calls, pos)
                            {calls, [ix | ixs]}
                        end
                    end
                    {hand_ixs, call_ixs}
                    # |> IO.inspect(label: "hand_ixs, call_ixs", charlists: :as_lists, limit: :infinity)
                end
            end
          end)
          |> Enum.reject(&is_nil/1)
          |> Enum.min_by(fn {hand_ixs, call_ixs} -> {-length(call_ixs), length(hand_ixs)} end, &<=/2, fn -> {[], []} end)
        true -> {[], []}
      end
      # special case yakuhai and ura
      title = cond do
        name in ["White Dragon", "Green Dragon", "Red Dragon", "Haku", "Hatsu", "Chun", "Prevalent Wind", "Round Wind", "Seat Wind"] -> "Yakuhai"
        name in ["Ura", "Shadow Dora", "Shadow Ura"] -> "Dora"
        true -> name
      end
      rules_text = state.rules_text
      |> Map.values()
      |> Enum.reject(&Enum.empty?/1)
      |> Enum.concat()
      |> Enum.find(fn {t, _} -> t == title end)
      {desc, desc_vars} = case rules_text do
        {_title, {text, vars, _priority}} -> {text, vars}
        _ -> {"", %{}}
      end
      %{yaku_hints |
        hand_ixs: hand_ixs,
        call_ixs: call_ixs,
        desc: desc,
        desc_vars: desc_vars,
      }
    else nil end
  end





  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :seat, :any, required: true
  attr :dir, :any, required: true
  attr :delta_score, :any, required: true
  attr :name, :any, required: true
  attr :score, :any, required: true
  attr :placement, :any, required: true
  def score_badge(assigns) do
    ~H"""
    <div class={["score-badge", @dir]}>
      <div class="initial-score"><%= @score %></div>
      <%= if @delta_score != 0 do %>
        <div class={["delta-score", if @delta_score >= 0 do "positive" else "negative" end]}>
          <%= if @delta_score >= 0 do "+" else "−" end %>
          <%= Utils.try_integer(round(abs(@delta_score) * 100) / 100) %>
        </div>
      <% end %>
      <div class="hline"></div>
      <div class="player-name"><%= if @name == "" do "Player" else @name end %></div>
      <div class="placement"><div class="placement-place"><%= dt(@lang, @placement) %></div></div>
    </div>
    """
  end










  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :seat, :any, required: true
  attr :players, :any, required: true
  attr :winners, :any, required: true
  attr :delta_scores, :any, required: true
  attr :delta_scores_reason, :any, required: true
  attr :timer, :any, required: true
  attr :arrow_hovered, :any, required: true
  attr :waiting_on_timer, :any, required: true
  attr :visible_screen, :any, required: true
  attr :available_seats, :any, required: true
  attr :txns, :any, required: true
  attr :kyoku, :any, required: true
  attr :next_dealer, :any, required: true
  attr :rules_ref, :any, required: true
  def score_window(assigns) do
    ~H"""
    <div class={["game-modal-container", @visible_screen != :scores && "inactive"]}>
      <div class={["game-modal", "game-modal-hide"] ++ get_arrow_classes(@seat, @txns)}>
        <svg class="arrow t2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2u" style="--xpos: 6.875; --ypos: 3; --rotate: 90; --length: 7.5;"><use href="#arrow"/></svg>
        <svg class="arrow u2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2t" style="--xpos: 6.875; --ypos: 10.5; --rotate: -90; --length: 7.5;"><use href="#arrow"/></svg>
        <svg class="arrow k2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2s" style="--xpos: 4.5; --ypos: 6.625; --rotate: 0; --length: 5;"><use href="#arrow"/></svg>
        <svg class="arrow s2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2k" style="--xpos: 9.25; --ypos: 6.625; --rotate: 180; --length: 5;"><use href="#arrow"/></svg>
        <svg class="curve k2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2u" style="--xscale: 1; --yscale: 1; --xpos: 2.25; --ypos: 8;"><use href="#curve"/></svg>
        <svg class="curve s2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2u" style="--xscale: -1; --yscale: 1; --xpos: 8.75; --ypos: 8;"><use href="#curve"/></svg>
        <svg class="curve s2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2t" style="--xscale: -1; --yscale: -1; --xpos: 8.75; --ypos: 1.5;"><use href="#curve"/></svg>
        <svg class="curve k2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2t" style="--xscale: 1; --yscale: -1; --xpos: 2.25; --ypos: 1.5;"><use href="#curve"/></svg>
        <svg class="curve u2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2k" style="--xscale: 1; --yscale: 1; --xpos: 2.25; --ypos: 8;"><use href="#curve2"/></svg>
        <svg class="curve u2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2s" style="--xscale: -1; --yscale: 1; --xpos: 8.75; --ypos: 8;"><use href="#curve2"/></svg>
        <svg class="curve t2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2s" style="--xscale: -1; --yscale: -1; --xpos: 8.75; --ypos: 1.5;"><use href="#curve2"/></svg>
        <svg class="curve t2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2k" style="--xscale: 1; --yscale: -1; --xpos: 2.25; --ypos: 1.5;"><use href="#curve2"/></svg>
        <%= if not Enum.empty?(@delta_scores) do %>
          <div class="delta-score-reason" style={"--width: #{String.length(@delta_scores_reason)}"} :if={@delta_scores_reason}><%= dt(@lang, @delta_scores_reason) %></div>
          <% placements = calculate_placements(@players, @delta_scores) %>
          <%= for dir <- [:self, :shimocha, :toimen, :kamicha], Utils.get_seat(@seat, dir) in @available_seats do %>
            <.score_badge
              lang={@lang}
              client_settings={@client_settings}
              seat={Utils.get_seat(@seat, dir)}
              dir={dir}
              delta_score={@delta_scores[Utils.get_seat(@seat, dir)]}
              name={@players[Utils.get_seat(@seat, dir)].nickname}
              score={@players[Utils.get_seat(@seat, dir)].score}
              placement={placements[Utils.get_seat(@seat, dir)]} />
          <% end %>
        <% end %>
        <div class={["score-ledger-container"] ++ [@arrow_hovered]} :if={@txns != nil and @players != nil}>
          <%= for {key, _total, line_items} <- format_txns(@txns, @seat, @players) do %>
            <table class={["score-ledger", key]}>
              <thead><tr>
                <th colspan="6"><%= key_title(@players, @seat, key) %>
                  <div class="score-ledger-mini">
                    <span class={["mini-self" | if mini_highlight?(key, :self) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :self) in @available_seats}></span>
                    <span class={["mini-shimocha" | if mini_highlight?(key, :shimocha) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :shimocha) in @available_seats}></span>
                    <span class={["mini-toimen" | if mini_highlight?(key, :toimen) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :toimen) in @available_seats}></span>
                    <span class={["mini-kamicha" | if mini_highlight?(key, :kamicha) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :kamicha) in @available_seats}></span>
                  </div>
                </th>
              </tr></thead>
              <tbody>
                <%= for %{op: op, prev: prev, amount: amount, result: result, reason: reason} <- line_items do %>
                  <tr class={if reason == "Total" do "score-ledger-total" else nil end}>
                    <td class=""><%= if is_number(prev) do prev else prev end %></td>
                    <td class="score-ledger-op"><%= display_op(op) %></td>
                    <td class="score-ledger-amount"><%= if amount != nil do Utils.try_integer(round(amount * 100) / 100) else "" end %></td>
                    <td><%= if op != nil do "=" else "" end %></td>
                    <td class="score-ledger-result"><%= if result != nil do Utils.try_integer(round(result * 100) / 100) else "" end %></td>
                    <td class="score-ledger-reason"><%= dt(@lang, reason) %></td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          <% end %>
        </div>
      </div>
      <div class="renchan-choice-container" :if={@seat == Riichi.get_east_player_seat(@kyoku, @available_seats) and "renchan_choice" in @players[@seat].status}>
        <input id="renchan-choice" type="checkbox" phx-cancellable-click="toggle_next_dealer" checked={@renchan}>
        <label for="renchan-choice" class="renchan-choice">
          <%= if "renchan" in @players[@seat].status do %>
            <%= t(@lang, "Keeping dealership") %>
          <% else %>
            <%= if @is_last_round do %>
              <%= t(@lang, "Ending game") %>
            <% else %>
              <%= t(@lang, "Passing dealership") %>
            <% end %>
          <% end %>
        </label>
      </div>
      <div class="timer" phx-cancellable-click="ready_for_next_round">
        <%= cond do %>
          <% @timer == -1 -> %> <%= t(@lang, "Dismiss") %>
          <% @waiting_on_timer -> %> <%= t(@lang, "Waiting... ") %> (<%= @timer %>)
          <% true -> %> <%= t(@lang, "Skip") %> (<%= @timer %>)
        <% end %>
      </div>
      <svg>
        <symbol id="arrow">
          <defs>
            <linearGradient id="fade" x2="1">
              <stop offset="0%" stop-color="white" stop-opacity="0"/>
              <stop offset="100%" stop-color="white" stop-opacity="1"/>
            </linearGradient>
            <mask id="tailMask" maskContentUnits="userSpaceOnUse">
              <rect x="70" y="-50%" width="45" height="max(99999px, 100%)" fill="url(#fade)" stroke-width="0px"/>
              <rect x="115" y="-50%" width="max(99999px, 100%)" height="max(99999px, 100%)" fill="white" stroke-width="0px"/>
            </mask>
          </defs>
          <rect mask="url(#tailMask)" x="0" y="0" width="100%" height="50" style="transform:translate(-70px,calc(50% - 25px))"/>
          <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50" style="transform:translateX(calc(100% - 100px))"/>
        </symbol>
        <symbol id="curve" viewBox="0 0 125 200" overflow="visible">
          <defs>
            <linearGradient id="fade2" x1="0%" y1="100%" x2="100%" y2="100%">
              <stop offset="0%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="0"/>
            </linearGradient>
            <marker id="arrowhead2" viewBox="0 25 200 175" markerUnits="userSpaceOnUse" markerWidth="50" markerHeight="40" refX="90" refY="100" orient="0" fill="context-stroke">
              <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50 z" fill="white"/>
            </marker>
          </defs>
          <path d="M0,0 Q0,200 130,200" fill="none" stroke="url(#fade2)" stroke-width="12" marker-end="url(#arrowhead2)"/>
        </symbol>
        <symbol id="curve2" viewBox="0 0 125 200" overflow="visible">
          <defs>
            <linearGradient id="fade3" x1="0%" y1="100%" x2="0%" y2="0%">
              <stop offset="0%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="0"/>
            </linearGradient>
            <marker id="arrowhead3" viewBox="0 25 200 175" markerUnits="userSpaceOnUse" markerWidth="50" markerHeight="40" refX="90" refY="100" orient="-90deg" fill="context-stroke">
              <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50 z" fill="white"/>
            </marker>
          </defs>
          <path d="M150,200 Q0,200 0,0" fill="none" stroke="url(#fade3)" stroke-width="12" marker-end="url(#arrowhead3)"/>
        </symbol>
      </svg>
    </div>
    """
  end

  def get_name(seat, players) do
    cond do
      seat == nil -> "Pot"
      not Map.has_key?(players, seat) -> ""
      true ->
        ret = players[seat].nickname
        ret = if ret == "" or ret == nil do Atom.to_string(seat) |> String.capitalize() else ret end
        ret
    end
  end

  def format_txns(txns, seat, _players) do
    # first make ledger for arrows
    ret = for txn = %{from: from, to: to, line_items: line_items} <- txns, from != nil, reduce: [] do
      ret -> [{make_key(seat, from, to), Payment.get_txn_result(txn), Enum.reverse(line_items)} | ret]
    end
    # then make ledgers for individual players
    ret = for {seat2, txn} <- Payment.consolidate_txns(txns), reduce: ret do
      ret when seat2 == nil -> ret
      ret ->
        result = Payment.get_txn_result(txn)
        if result == 0 do
          ret
        else
          line_items = [%{op: nil, prev: nil, amount: nil, result: result, reason: "Total"} | txn.line_items]
          [{Utils.get_relative_seat(seat, seat2) |> Atom.to_string(), result, Enum.reverse(line_items)} | ret]
        end
    end
    
    ret
  end

  def get_arrow_classes(seat, txns) do
    Enum.flat_map(txns, fn %{from: from, to: to} -> case {from && Utils.get_relative_seat(seat, from), to && Utils.get_relative_seat(seat, to)} do
      {:shimocha, :shimocha} -> ["shimocha"]
      {:shimocha, :toimen  } -> ["s2t"]
      {:shimocha, :kamicha } -> ["s2k"]
      {:shimocha, :self    } -> ["s2u"]
      {:toimen,   :shimocha} -> ["t2s"]
      {:toimen,   :toimen  } -> ["toimen"]
      {:toimen,   :kamicha } -> ["t2k"]
      {:toimen,   :self    } -> ["t2u"]
      {:kamicha,  :shimocha} -> ["k2s"]
      {:kamicha,  :toimen  } -> ["k2t"]
      {:kamicha,  :kamicha } -> ["kamicha"]
      {:kamicha,  :self    } -> ["k2u"]
      {:self,     :shimocha} -> ["u2s"]
      {:self,     :toimen  } -> ["u2t"]
      {:self,     :kamicha } -> ["u2k"]
      {:self,     :self    } -> ["self"]
      _                      -> []
    end end) |> Enum.uniq()
  end

  def display_op(op) do
    case op do
      "+" -> "+"
      "-" -> "-"
      "*" -> "×"
      "/" -> "÷"
      "**" -> "^"
      "round" -> "↕"
      "round_up" -> "↑"
      "round_down" -> "↓"
      "floor_div" -> "÷"
      "mod" -> "%"
      "min" -> "min"
      "max" -> "max"
      _  -> ""
    end
  end

  def make_key(seat, from, to) do
    if from === nil or to === nil do
      "pot"
    else
      case {Utils.get_relative_seat(seat, from), Utils.get_relative_seat(seat, to)} do
        {:self, :self}         -> "self"
        {:self, :shimocha}     -> "u2s"
        {:self, :toimen}       -> "u2t"
        {:self, :kamicha}      -> "u2k"
        {:shimocha, :self}     -> "s2u"
        {:shimocha, :shimocha} -> "shimocha"
        {:shimocha, :toimen}   -> "s2t"
        {:shimocha, :kamicha}  -> "s2k"
        {:toimen, :self}       -> "t2u"
        {:toimen, :shimocha}   -> "t2s"
        {:toimen, :toimen}     -> "toimen"
        {:toimen, :kamicha}    -> "t2k"
        {:kamicha, :self}      -> "k2u"
        {:kamicha, :shimocha}  -> "k2s"
        {:kamicha, :toimen}    -> "k2t"
        {:kamicha, :kamicha}   -> "kamicha"
      end
    end
  end

  def key_title(players, seat, key) do
    u = Utils.get_seat(seat, :self)
    s = Utils.get_seat(seat, :shimocha)
    t = Utils.get_seat(seat, :toimen)
    k = Utils.get_seat(seat, :kamicha)
    dirs = Map.new(%{u: u, s: s, t: t, k: k}, fn {key, seat2} ->
      name = get_name(seat2, players)
      {key, if name == "" do Utils.get_seat(seat2, :self) |> Atom.to_string() |> String.capitalize() else name end}
    end)
    case key do
      "self"     -> dirs.u
      "shimocha" -> dirs.s
      "toimen"   -> dirs.t
      "kamicha"  -> dirs.k
      "t2u"      -> dirs.t <> " → " <> dirs.u
      "u2t"      -> dirs.u <> " → " <> dirs.t
      "k2s"      -> dirs.k <> " → " <> dirs.s
      "s2k"      -> dirs.s <> " → " <> dirs.k
      "k2u"      -> dirs.k <> " → " <> dirs.u
      "s2u"      -> dirs.s <> " → " <> dirs.u
      "s2t"      -> dirs.s <> " → " <> dirs.t
      "k2t"      -> dirs.k <> " → " <> dirs.t
      "u2k"      -> dirs.u <> " → " <> dirs.k
      "u2s"      -> dirs.u <> " → " <> dirs.s
      "t2s"      -> dirs.t <> " → " <> dirs.s
      "t2k"      -> dirs.t <> " → " <> dirs.k
      "pot"      -> "pot"
      _ ->
        IO.puts("score_window_component.ex: key_title/3 got unknown key #{key}")
        "TODO"
    end
  end

  def mini_highlight?(key, dir) do
    u = dir == :self
    s = dir == :shimocha
    t = dir == :toimen
    k = dir == :kamicha
    case key do
      "self"     -> u
      "shimocha" -> s
      "toimen"   -> t
      "kamicha"  -> k
      "t2u"      -> t or u
      "u2t"      -> u or t
      "k2s"      -> k or s
      "s2k"      -> s or k
      "k2u"      -> k or u
      "s2u"      -> s or u
      "s2t"      -> s or t
      "k2t"      -> k or t
      "u2k"      -> u or k
      "u2s"      -> u or s
      "t2s"      -> t or s
      "t2k"      -> t or k
      _ -> "TODO"
    end
  end

  def calculate_placements(players, delta_scores) do
    players
    |> Enum.map(fn {seat, player} -> {seat, player.score + Map.get(delta_scores, seat, 0)} end)
    |> Enum.sort_by(fn {_seat, score} -> -score end)
    |> Enum.zip(["1st", "2nd", "3rd", "4th"])
    |> Map.new(fn {{seat, _score}, place} -> {seat, place} end)
  end










  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :players, :any, required: true
  attr :visible_screen, :any, required: true
  def end_window(assigns) do
    ~H"""
    <div class={["game-modal-container", @visible_screen != :game_end && "inactive"]}>
      <div class="game-modal game-modal-hide">
        <div class="scoreboard">
          <%= for {{name, score}, place} <- calculate_end_placements(@players) do %>
            <div class="placement">
              <div class="placement-place"><%= dt(@lang, place) %></div>
              <div class="placement-name"><%= name %>: <span class="placement-score"><%= score %></span></div>
            </div>
          <% end %>
        </div>
      </div>
      <button class="end-back-button" phx-cancellable-click="back">Return to room config</button>
    </div>
    """
  end

  def calculate_end_placements(players) do
    players
    |> Enum.map(fn {seat, player} -> {if player.nickname == nil do Atom.to_string(seat) else player.nickname end, player.score} end)
    |> Enum.sort_by(fn {_name, score} -> -score end)
    |> Enum.zip(["1st", "2nd", "3rd", "4th"])
  end











  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :error, :any, required: true
  def error_window(assigns) do
    ~H"""
    <div class={["game-modal-container", @error == nil && "inactive"]}>
      <div class="game-modal error-window">
        <%= if @error != nil do %>
          <h1><%= t(@lang, "Error") %>!</h1>
          <textarea class="error" readonly><%= dt(@lang, @error) %></textarea>
          <button class="dismiss-error" phx-click="dismiss_error">Dismiss</button>
        <% end %>
      </div>
    </div>
    """
  end











  def handle_modal_event("ready_for_next_round", _assigns, socket) do
    if is_pid(Map.get(socket.assigns, :game_state)) do
      if socket.assigns.seat != :spectator do
        GenServer.cast(socket.assigns.game_state, {:ready_for_next_round, socket.assigns.seat})
      end
      socket = push_event(socket, "clear-selection", %{})
      socket = push_event(socket, "clear-waits", %{})
      socket = assign(socket, :waiting_on_timer, true)
      socket = assign(socket, :prev_timer, socket.assigns.state.timer)
      {:halt, socket}
    else
      socket = if socket.assigns.state.visible_screen == :winner do
        assign(socket, :state, %{socket.assigns.state | visible_screen: :scores})
      else
        assign(socket, :state, %{socket.assigns.state | visible_screen: nil})
      end
      {:halt, socket}
    end
  end

  def handle_modal_event("toggle_next_dealer", _assigns, socket) do
    status = socket.assigns.state.players[socket.assigns.seat].status
    GenServer.cast(socket.assigns.game_state, {:toggle_next_dealer, socket.assigns.seat, "renchan" in status})
    {:halt, socket}
  end

  def handle_modal_event("arrow_hover", %{"key" => key}, socket) do
    socket = assign(socket, :arrow_hovered, key)
    {:halt, socket}
  end

  def handle_modal_event("arrow_hover_off", _assigns, socket) do
    socket = assign(socket, :arrow_hovered, nil);
    {:halt, socket}
  end

  def handle_modal_event("yaku_hover", %{"name" => name}, socket) do
    socket = assign(socket, :yaku_hover_info, get_yaku_hover_info(socket.assigns.state, name))
    {:halt, socket}
  end

  def handle_modal_event("yaku_hover_off", _assigns, socket) do
    socket = assign(socket, :yaku_hover_info, nil);
    {:halt, socket}
  end

  def handle_modal_event("dismiss_error", _assigns, socket) do
    if socket.assigns.game_state != nil do
      GenServer.cast(socket.assigns.game_state, :dismiss_error)
    end
    {:halt, socket}
  end

  def handle_modal_event(_event, _assigns, socket), do: {:cont, socket}
end
