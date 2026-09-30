defmodule RiichiAdvancedWeb.WinWindowComponent do
  alias RiichiAdvanced.Riichi, as: Riichi
  alias RiichiAdvanced.Utils, as: Utils
  use RiichiAdvancedWeb, :live_component
  import RiichiAdvancedWeb.Translations

  def mount(socket) do
    socket = assign(socket, :winner, nil)
    socket = assign(socket, :timer, 0)
    socket = assign(socket, :waiting_on_timer, false)
    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class={["game-modal-container", @visible_screen != :winner && "inactive"]}>
      <div class="game-modal game-modal-hide">
        <%= if @winner != nil and Map.has_key?(@winner, :yaku) and @winner.yaku != nil do %>
          <div class="winning-hand-container">
            <div class="hand winning-hand">
              <div class={Utils.get_tile_class(tile, i, assigns)} :for={{tile, i} <- Enum.with_index(@winner.arranged_hand)}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
              <%= for {{name, call}, i} <- Enum.with_index(process_calls(@winner.arranged_calls)) do %>
                <div class={["call", (name == "_flowers" and length(call) > 3) && "winning-flowers"]}>
                  <div class="flower-count" :if={name == "_flowers" and length(call) > 3}>&#215;<%= length(call) %></div>
                  <div class={Utils.get_tile_class(tile, i, assigns)} :for={tile <- call}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                </div>
              <% end %>
              <div class="winning-tile-container call">
                <div class={Utils.get_tile_class(@winner.winning_tile, nil, assigns, ["winning-tile"])}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(@winner.winning_tile) %></div>
                <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
              </div>
            </div>
            <div class="hand winning-hand separated-hand">
              <%= for {tile, i} <- Enum.with_index(@winner.separated_hand) do %>
                <%= if Utils.has_attr?(tile, ["winning_tile"]) do %>
                  <div class="winning-tile-container">
                    <div class={Utils.get_tile_class(tile, i, assigns)}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                    <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
                  </div>
                <% else %>
                  <div class={Utils.get_tile_class(tile, i, assigns)}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                <% end %>
              <% end %>
              <%= for {{name, call}, i} <- Enum.with_index(process_calls(@winner.separated_calls)) do %>
                <div class={["call", (name == "_flowers" and length(call) > 3) && "winning-flowers"]}>
                  <div class="flower-count" :if={name == "_flowers" and length(call) > 3}>&#215;<%= length(call) %></div>
                  <div class={Utils.get_tile_class(tile, i, assigns)} :for={tile <- call}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(tile) %></div>
                </div>
              <% end %>
              <%= if not Enum.any?(@winner.separated_hand, &Utils.has_attr?(&1, ["winning_tile"])) do %>
                <div class="winning-tile-container call">
                  <div class={Utils.get_tile_class(@winner.winning_tile, nil, assigns, ["winning-tile"])}><%= raw RiichiAdvancedWeb.HandComponent.debug_tile(@winner.winning_tile) %></div>
                  <div class="winning-tile-text"><%= dt(@lang, @winner.winning_tile_text) %></div>
                </div>
              <% end %>
            </div>
          </div>
          <div class="yakus">
            <%= for {name, points} <- @winner.yaku do %>
              <div class="yaku">
                <% name = dt(@lang, name) %>
                <div class={["yaku-text", String.length(name) >= 12 && "small", String.length(name) >= 20 && "tiny"]}><%= name %></div>
                <div class="han-counter"><%= display_points(@lang, points) %></div>
              </div>
            <% end %>
          </div>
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

  def display_points(lang, points) do
    if is_list(points) do
      Enum.map_join(points, " ", &"#{if is_number(&1) do &1 else dt(lang, &1) end}")
    else
      Utils.try_integer(round(points * 100) / 100)
    end
  end

  def process_calls(calls) do
    # combine all flower calls into one call
    # the UI will display this specially if there are too many flowers
    {flowers, calls} = Enum.split_with(calls, fn {call_name, _call} -> call_name in Riichi.flower_names() end)
    Enum.reverse(calls) ++ [{"_flowers", Enum.flat_map(flowers, &Utils.call_to_tiles/1)}]
  end
end
