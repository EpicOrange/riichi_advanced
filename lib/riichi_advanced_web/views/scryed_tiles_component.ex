defmodule RiichiAdvancedWeb.ScryedTilesComponent do
  alias RiichiAdvanced.Utils, as: Utils
  use RiichiAdvancedWeb, :live_component

  def mount(socket) do
    socket = assign(socket, :game_state, nil)
    socket = assign(socket, :wall, [])
    socket = assign(socket, :wall_index, 0)
    socket = assign(socket, :num_scryed_tiles, 0)
    socket = assign(socket, :marking, %{})
    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="scryed-tiles-container">
      <div class={[@id]}>
        <%= if Enum.empty?(@marking) do %>
          <div class={Utils.get_tile_class(tile, i)} :for={{tile, i} <- prepare_scryed_tiles(@wall, @wall_index, @num_scryed_tiles, @named_scryed_tiles, @marking)}></div>
        <% else %>
          <%= for {tile, i} <- prepare_scryed_tiles(@wall, @wall_index, @num_scryed_tiles, @named_scryed_tiles, @marking) do %>
            <%= if GenServer.call(@game_state, {:can_mark?, @viewer, nil, i, :scry}) do %>
              <div class={Utils.get_tile_class(tile, i, ["markable"])} phx-cancellable-click="mark_tile" phx-target={@myself} phx-value-index={i}></div>
            <% else %>
              <%= if GenServer.call(@game_state, {:is_marked?, @viewer, nil, i, :scry}) do %>
                <div class={Utils.get_tile_class(tile, i, ["marked"])}></div>
              <% else %>
                <div class={Utils.get_tile_class(tile, i)}></div>
              <% end %>
            <% end %>
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  def prepare_scryed_tiles(wall, wall_index, num_scryed_tiles, named_scryed_tiles, _marking) do
    # need to pass in marking so that marking changes will update these tiles
    if not Enum.empty?(named_scryed_tiles) do
      named_scryed_tiles
    else
      Enum.slice(wall, wall_index, num_scryed_tiles)
    end
    |> Enum.with_index()
  end

  def handle_event("mark_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    GenServer.cast(socket.assigns.game_state, {:mark_tile, socket.assigns.viewer, nil, ix, :scry})
    {:noreply, socket}
  end

end
