defmodule RiichiAdvancedWeb.HandPianoComponent do
  alias RiichiAdvanced.Utils
  use RiichiAdvancedWeb, :live_component

  def mount(socket) do
    socket = socket
    |> assign(:hand, [])
    |> assign(:num_hand_keys, 0)
    |> assign(:num_draw_keys, 0)
    |> assign(:selected_index, nil)
    |> assign(:marking, %{})
    |> assign(:your_turn?, [])
    |> assign(:playable_indices, [])
    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div id="hand-piano-container" class="hand-piano-container" phx-hook="ShowWaitsHand" data-seat={@seat} data-viewer={@viewer} data-turn={@turn}>
      <%= if not Enum.empty?(@marking) do %>
        <%= for {i, can_mark, is_marked} <- prepare_mark_keys(assigns) do %>
          <%= cond do %>
            <% is_marked -> %>
              <div class={["hand-piano-key", "marked", "selected", i >= @num_hand_keys && "draw"]} phx-cancellable-click="unmark_tile" phx-target={@myself} phx-value-index={i} data-id={i}></div>
            <% can_mark -> %>
              <div class={["hand-piano-key", "markable", i >= @num_hand_keys && "draw"]} phx-cancellable-click="mark_tile" phx-target={@myself} phx-value-index={i} data-id={i}></div>
            <% true -> %>
              <div class={["hand-piano-key", "inactive", i >= @num_hand_keys && "draw"]} data-id={i}></div>
          <% end %>
        <% end %>
      <% else %>
        <%= for i <- prepare_keys(@hand) do %>
          <%= if not @your_turn? or i in @playable_indices do %>
            <div class={["hand-piano-key", @selected_index == i && "selected", i >= @num_hand_keys && "draw"]} phx-cancellable-click="play_tile" phx-target={@myself} phx-value-index={i} data-id={i}></div>
          <% else %>
            <div class={["hand-piano-key", "inactive", i >= @num_hand_keys && "draw"]} data-id={i}></div>
          <% end %>
        <% end %>
      <% end %>
    </div>
    """
  end

  def handle_event("play_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    socket.assigns.play_tile.(ix)
    socket = assign(socket, :selected_index, ix)
    {:noreply, socket}
  end

  def handle_event("mark_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    socket.assigns.mark_tile.(ix, :hand)
    {:noreply, socket}
  end

  def handle_event("unmark_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    socket.assigns.unmark_tile.(ix, :hand)
    {:noreply, socket}
  end

  def prepare_keys(hand) do
    hand
    |> Enum.with_index()
    |> Enum.reject(fn {tile, _i} -> Utils.strip_attrs(tile) == :"4x" or Utils.has_attr?(tile, "hidden") end)
    |> Enum.map(fn {_tile, i} -> i end)
  end

  def prepare_mark_keys(assigns) do
    # just return 0..@num_keys
    # we need to pass in assigns so that marking changes will update keys
    assigns.hand
    |> Enum.with_index()
    |> Enum.reject(fn {tile, _i} -> Utils.strip_attrs(tile) == :"4x" or Utils.has_attr?(tile, "hidden") end)
    |> Enum.map(fn {_tile, i} -> {
      i,
      GenServer.call(assigns.game_state, {:can_mark?, assigns.viewer, assigns.seat, i, :hand}),
      GenServer.call(assigns.game_state, {:is_marked?, assigns.viewer, assigns.seat, i, :hand})
    } end)
  end
end
