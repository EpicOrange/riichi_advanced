defmodule RiichiAdvancedWeb.HandComponent do
  alias Phoenix.LiveView.JS
  alias RiichiAdvanced.GameState.Debug, as: Debug
  alias RiichiAdvanced.Riichi, as: Riichi
  alias RiichiAdvanced.Utils, as: Utils
  use RiichiAdvancedWeb, :live_component

  def mount(socket) do
    socket = assign(socket, :your_hand?, false)
    socket = assign(socket, :revealed?, false)
    socket = assign(socket, :played_tile, nil)
    socket = assign(socket, :played_tile_index, nil)
    socket = assign(socket, :just_called, nil)
    socket = assign(socket, :just_upgraded, nil)
    socket = assign(socket, :just_called_flower, nil)
    socket = assign(socket, :called_tile, nil)
    socket = assign(socket, :call_choice, nil)
    socket = assign(socket, :last_discard, nil)
    socket = assign(socket, :playable_indices, [])
    socket = assign(socket, :status, [])
    socket = assign(socket, :calls, [])
    socket = assign(socket, :aside, [])
    socket = assign(socket, :draw, [])
    socket = assign(socket, :marking, %{})
    socket = assign(socket, :dead_hand_buttons, false)
    socket = assign(socket, :tile_assigns, %{reveal_hidden_tiles: false, your_hand?: false})
    {:ok, socket}
  end

  def render(assigns) do
    # if assigns.seat == :east do assigns.__changed__|> IO.inspect(label: "Rerendering #{assigns.seat}", charlists: :as_lists, limit: :infinity) end
    ~H"""
    <div id={@id} class={[@id, @just_called != nil && "just-called", @just_upgraded != nil && "just-upgraded", @just_called_flower != nil && "just-called-flower", not Enum.empty?(@marking) && "marking", @your_turn? && "your-turn"]} phx-hook="Hand" phx-mounted={JS.ignore_attributes(["no-anim"])} data-seat={@seat}>
      <%= if @your_hand? do %>
        <%= if not Enum.empty?(@marking) and @viewer != :spectator do %>
          <div class={[@id, "tiles"]} phx-hook="SortableHand" id={@id <> " tiles"}>
            <%= for {i, tile, removed, _highlight} <- prepare_hand(@hand, @revealed?, @your_hand?, @your_turn?, @called_tile, @call_choice, @played_tile_index, @marking) do %>
              <%= cond do %>
                <% removed -> %>
                  <div class={["tile", Utils.strip_attrs(tile), "removed"]} data-id={i}><%= raw debug_tile(tile) %></div>
                <% GenServer.call(@game_state, {:can_mark?, @viewer, @seat, i, :hand}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["markable"])} phx-cancellable-click="mark_tile" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% GenServer.call(@game_state, {:is_marked?, @viewer, @seat, i, :hand}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["marked", "selected"])} phx-cancellable-click="unmark_tile" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% @your_turn? -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["inactive"])} data-id={i}><%= raw debug_tile(tile) %></div>
                <% true -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns)} data-id={i}><%= raw debug_tile(tile) %></div>
              <% end %>
            <% end %>
            <%= for {tile, i} <- prepare_draw(@draw, @hand_length, @revealed?, @your_hand?, @played_tile_index, @marking) do %>
              <%= cond do %>
                <% GenServer.call(@game_state, {:can_mark?, @viewer, @seat, i, :hand}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw", "markable"])} phx-cancellable-click="mark_tile" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% GenServer.call(@game_state, {:is_marked?, @viewer, @seat, i, :hand}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw", "marked", "selected"])} phx-cancellable-click="unmark_tile" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% true -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw", "inactive"])} data-id={i}><%= raw debug_tile(tile) %></div>
              <% end %>
            <% end %>
          </div>
        <% else %>
          <div class={[@id, "tiles"]} phx-hook="SortableHand" id={@id <> " tiles"}>
            <%= for {i, tile, removed, highlight} <- prepare_hand(@hand, @revealed?, @your_hand?, @your_turn?, @called_tile, @call_choice, @played_tile_index, @marking) do %>
              <%= cond do %>
                <% removed -> %>
                  <div class={["tile", Utils.strip_attrs(tile), "removed"]} data-id={i}><%= raw debug_tile(tile) %></div>
                <% i in @playable_indices -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, [highlight && "highlight"])} phx-mounted={JS.ignore_attributes(["selected", "played"])} data-id={i}><%= raw debug_tile(tile) %></div>
                <% @your_turn? -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["inactive", highlight && "highlight"])} data-id={i}><%= raw debug_tile(tile) %></div>
                <% true -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, [highlight && "highlight"])} data-id={i}><%= raw debug_tile(tile) %></div>
              <% end %>
            <% end %>
            <%= for {tile, i} <- prepare_draw(@draw, @hand_length, @revealed?, @your_hand?, @played_tile_index, @marking) do %>
              <%= cond do %>
                <% i in @playable_indices -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw"])} phx-mounted={JS.ignore_attributes(["selected", "played"])} data-id={i}><%= raw debug_tile(tile) %></div>
                <% true -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw", "inactive"])} data-id={i}><%= raw debug_tile(tile) %></div>
              <% end %>
            <% end %>
          </div>
        <% end %>
      <% else %>
        <%= if @revealed? do %>
          <div class={[@id, "tiles"]}>
            <%= for {i, tile, removed, highlight} <- prepare_hand(@hand, @revealed?, @your_hand?, @your_turn?, @called_tile, @call_choice, @played_tile_index, @marking) do %>
              <div class={Utils.get_tile_class(tile, i, @tile_assigns, [removed && "removed", highlight && "highlight"])} data-id={i}><%= raw debug_tile(tile) %></div>
            <% end %>
            <%= for {tile, i} <- prepare_draw(@draw, @hand_length, @revealed?, @your_hand?, @played_tile_index, @marking) do %>
              <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw"])} data-id={i}><%= raw debug_tile(tile) %></div>
            <% end %>
          </div>
        <% else %>
          <div class={@id <> " tiles inactive"} id={@id <> " tiles inactive"}>
            <%= for {i, tile, removed, highlight} <- prepare_hand(@hand, @revealed?, @your_hand?, @your_turn?, @called_tile, @call_choice, @played_tile_index, @marking) do %>
              <div class={Utils.get_tile_class(tile, i, @tile_assigns, [removed && "removed", highlight && "highlight"])} data-id={i}><%= raw debug_tile(tile) %></div>
            <% end %>
            <%= for {tile, i} <- prepare_draw(@draw, @hand_length, @revealed?, @your_hand?, @played_tile_index, @marking) do %>
              <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["draw"])} data-id={i}><%= raw debug_tile(tile) %></div>
            <% end %>
          </div>
        <% end %>
      <% end %>
      <div class={@id <> " calls"} id={@id <> " calls"}>
        <%= if not Enum.empty?(@marking) and @viewer != :spectator do %>
          <%= for {{_name, call}, i} <- prepare_calls(@calls, @marking) do %>
            <div class="dead-hand-button inactive" :if={@dead_hand_buttons and i == 0 and @seat != @viewer and @viewer != :spectator}></div>
            <%= cond do %>
              <% GenServer.call(@game_state, {:can_mark?, @viewer, @seat, i, :calls}) -> %>
                <div class="call" phx-cancellable-click="mark_call" phx-target={@myself} phx-value-index={i} data-id={i}>
                  <div class={Utils.get_tile_class(tile, i+100, @tile_assigns, ["markable"])} :for={tile <- call}><%= raw debug_tile(tile) %></div>
                </div>
              <% GenServer.call(@game_state, {:is_marked?, @viewer, @seat, i, :calls}) -> %>
                <div class="call" phx-cancellable-click="unmark_call" phx-target={@myself} phx-value-index={i} data-id={i}>
                  <div class={Utils.get_tile_class(tile, i+100, @tile_assigns, ["marked"])} :for={tile <- call}><%= raw debug_tile(tile) %></div>
                </div>
              <% true -> %>
                <div class="call" phx-target={@myself} phx-value-index={i} data-id={i}>
                  <div class={Utils.get_tile_class(tile, i+100, @tile_assigns)} :for={tile <- call}><%= raw debug_tile(tile) %></div>
                </div>
            <% end %>
          <% end %>
        <% else %>
          <%= for {{_name, call}, i} <- prepare_calls(@calls, @marking) do %>
            <div class={["dead-hand-button", (not @your_turn? || @dead_hand?) && "inactive"]} phx-cancellable-click="declare_dead_hand" phx-value-seat={@seat} :if={@dead_hand_buttons and i == 0 and @seat != @viewer and @viewer != :spectator}></div>
            <div class={["call", @just_called == i && "just-called", @just_upgraded == i && "just-upgraded"]} data-id={i}>
              <div class={Utils.get_tile_class(tile, i+100, @tile_assigns)} :for={tile <- call}><%= raw debug_tile(tile) %></div>
            </div>
          <% end %>
        <% end %>
        <div class="call aside">
          <%= for {tile, i} <- prepare_aside(@aside, @revealed?, @your_hand?, @marking) do %>
            <%= if not Enum.empty?(@marking) and @viewer != :spectator do %>
              <%= cond do %>
                <% GenServer.call(@game_state, {:can_mark?, @viewer, @seat, i, :aside}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["markable"])} phx-cancellable-click="mark_aside" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% GenServer.call(@game_state, {:is_marked?, @viewer, @seat, i, :aside}) -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns, ["marked"])}  phx-cancellable-click="unmark_aside" phx-target={@myself} phx-value-index={i} data-id={i}><%= raw debug_tile(tile) %></div>
                <% true -> %>
                  <div class={Utils.get_tile_class(tile, i, @tile_assigns)} data-id={i}><%= raw debug_tile(tile) %></div>
              <% end %>
            <% else %>
              <div class={Utils.get_tile_class(tile, i, @tile_assigns)} data-id={i}><%= raw debug_tile(tile) %></div>
            <% end %>
          <% end %>
        </div>
      </div>
      <div class={@id <> " flowers"} id={@id <> " flowers"}>
        <%= for {{_name, call}, i} <- prepare_flowers(@calls, @marking) do %>
          <div class={Utils.get_tile_class(tile, i, @tile_assigns)} data-id={i} :for={tile <- call}><%= raw debug_tile(tile) %></div>
        <% end %>
      </div>
    </div>
    """
  end

  def handle_event("reposition", %{"new" => to, "old" => from}, socket) do
    send(self(), {:reindex_hand, from, to})
    {:noreply, socket}
  end

  def handle_event("mark_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:mark_tile, socket.assigns.seat, ix, :hand})
    {:noreply, socket}
  end

  def handle_event("unmark_tile", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:unmark_tile, socket.assigns.seat, ix, :hand})
    {:noreply, socket}
  end

  def handle_event("mark_call", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:mark_tile, socket.assigns.seat, ix, :calls})
    {:noreply, socket}
  end

  def handle_event("unmark_call", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:unmark_tile, socket.assigns.seat, ix, :calls})
    {:noreply, socket}
  end

  def handle_event("mark_aside", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:mark_tile, socket.assigns.seat, ix, :aside})
    {:noreply, socket}
  end

  def handle_event("unmark_aside", %{"index" => index}, socket) do
    {ix, _} = Integer.parse(index)
    send(self(), {:unmark_tile, socket.assigns.seat, ix, :aside})
    {:noreply, socket}
  end

  def hide_tiles(tiles, public?, your_hand?) do
    Enum.map(tiles, fn tile ->
      cond do
        Utils.strip_attrs(tile) == :"4x" -> :"4x"
        Utils.has_attr?(tile, "revealed") -> tile
        Utils.has_attr?(tile, "facedown") and not your_hand? -> :"1x"
        public? or your_hand? -> tile
        Debug.debug_hands() -> {:"1x", ["#{Utils.strip_attrs(tile)}" | Utils.get_attrs(tile)]}
        true -> :"1x"
      end
    end)
  end

  def sort_value_by_visibility({tile, i}, revealed?, played_tile_index) do
    visible = revealed? or Utils.has_attr?(tile, ["revealed"]) and played_tile_index != i
    if visible do i + 100 else i end
  end

  def prepare_hand(hand, revealed?, your_hand?, your_turn?, called_tile, call_choice, played_tile_index, _marking) do
    # map tiles to [{index, tile, is_last_discard, is highlighted}]
    # even if we didn't use assigns, we need to pass in assigns so that marking changes will update these tiles
    # need to pass in marking so that marking changes will update these tiles
    highlighted_indices = if your_hand? and called_tile != nil do
      call_choice = if call_choice != nil do call_choice else [] end
      highlighted_tiles = if your_turn? do [called_tile] ++ call_choice else call_choice end
      {indices, _call_choice} = for {tile, i} <- Enum.with_index(hand), reduce: {[], highlighted_tiles} do
        {indices, tiles} ->
          case Enum.find_index(tiles, &Utils.same_tile(&1, tile)) do
            nil -> {indices, tiles}
            choice_ix -> {[i | indices], List.delete_at(tiles, choice_ix)}
          end
      end
      indices
    else [] end
    hand
    |> hide_tiles(revealed?, your_hand?)
    |> Enum.with_index()
    |> Enum.sort_by(&sort_value_by_visibility(&1, revealed?, played_tile_index))
    |> Enum.map(fn {tile, i} -> {
      if played_tile_index != nil and i >= played_tile_index do i-1 else i end,
      tile,
      i == played_tile_index,
      i in highlighted_indices
    } end)
  end

  def prepare_draw(draw, hand_length, revealed?, your_hand?, played_tile_index, _marking) do
    # map tiles to [{tile, index}]
    # need to pass in marking so that marking changes will update these tiles
    draw
    |> hide_tiles(revealed?, your_hand?)
    |> Enum.with_index()
    |> Enum.map(fn {tile, ix} -> {tile, ix + hand_length} end)
    |> Enum.sort_by(&sort_value_by_visibility(&1, revealed?, played_tile_index))
  end

  def prepare_calls(calls, _marking) do
    # map calls to [{call, index}], omitting flowers
    # we need to pass in marking so that marking changes will update these tiles
    calls
    |> Enum.with_index()
    |> Enum.reject(fn {{name, _call}, _i} -> name in Riichi.flower_names() end)
  end

  def prepare_flowers(calls, _marking) do
    # map calls to [{flower, index}]
    # we need to pass in marking so that marking changes will update these tiles
    calls
    |> Enum.with_index()
    |> Enum.filter(fn {{name, _call}, _i} -> name in Riichi.flower_names() end)
  end

  def prepare_aside(aside, revealed?, your_hand?, _marking) do
    # map tiles to [{tile, index}]
    # we need to pass in marking so that marking changes will update these tiles
    aside
    |> hide_tiles(revealed?, your_hand?)
    |> Enum.with_index()
    |> Enum.sort_by(&sort_value_by_visibility(&1, revealed?, nil))
  end

  # may be untrusted input, so we must validate
  @valid_tile_regex ~r/^[0-9]+[a-z]$/
  @valid_attr_regex ~r/^[a-zA-Z0-9_]+$/
  def debug_tile(tile) do
    if Debug.debug_hands() do
      attrs = Utils.get_attrs(tile)
      tile_id = Utils.strip_attrs(tile)
      if Regex.match?(@valid_tile_regex, Atom.to_string(tile_id)) and Enum.all?(attrs, &Regex.match?(@valid_attr_regex, &1)) do
        attr_string = Enum.map_join(attrs, &"<span>#{&1}</span>")
        "<span class=\"tile-debug\">#{tile_id}#{attr_string}</span>"
      else "" end
    else "" end
  end

  def update(assigns, socket) do
    {played_tile, played_tile_index} = Map.get(assigns, :last_discard) || {socket.assigns.played_tile, socket.assigns.played_tile_index}
    # randomize position of played tile (if tedashi)
    assigns = if played_tile_index != nil do
      not_visible = not socket.assigns.revealed? and played_tile_index < length(socket.assigns.hand) and not Utils.has_attr?(Enum.at(socket.assigns.hand, played_tile_index), ["revealed"])
      if not_visible do
        if socket.assigns.played_tile_index == nil do
          assigns
          |> Map.put(:played_tile_index, Enum.random(0..length(socket.assigns.hand)-1))
        else
          assigns
          |> Map.put(:played_tile, socket.assigns.played_tile)
          |> Map.put(:played_tile_index, socket.assigns.played_tile_index)
        end
      else
        assigns
        |> Map.put(:played_tile, played_tile)
        |> Map.put(:played_tile_index, played_tile_index)
      end
    else assigns end

    # if Map.get(socket.assigns, :seat) == :east do
    #   Map.take(assigns, [:last_discard, :played_tile, :played_tile_index]) |> IO.inspect(label: "updated for east", charlists: :as_lists, limit: :infinity)
    # end

    # animate incoming calls
    socket = if Map.has_key?(assigns, :calls) do
      changed_call_index = if length(socket.assigns.calls) < length(assigns.calls) do
        length(assigns.calls) - 1
      else
        Enum.zip(socket.assigns.calls, assigns.calls)
        |> Enum.find_index(fn {old, new} -> old != new end)
      end
      if changed_call_index != nil do
        {last_call_name, _last_call} = Enum.at(assigns.calls, -1)
        key = cond do
          last_call_name in Riichi.flower_names() -> :just_called_flower
          length(socket.assigns.calls) == length(assigns.calls) -> :just_upgraded
          true -> :just_called
        end
        socket = assign(socket, key, changed_call_index)
        socket
      else socket end
    else socket end

    socket = assigns
    |> Map.drop([:flash])
    |> Enum.reduce(socket, fn {key, value}, acc_socket -> assign(acc_socket, key, value) end)

    # animate played tile by inserting an invisible tile at its index
    socket = if socket.assigns.played_tile_index != nil do
      actual_hand = socket.assigns.hand
      socket = assign(socket, :hand, List.insert_at(actual_hand, socket.assigns.played_tile_index, socket.assigns.played_tile))
      socket
    else socket end

    # subset of assigns that need to be passed to tiles to render tile classes
    socket = assign(socket, :tile_assigns, Map.take(socket.assigns, [:reveal_hidden_tiles, :your_hand?]))

    {:ok, socket}
  end

end
