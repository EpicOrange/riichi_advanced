defmodule RiichiAdvancedWeb.YakuSelectionComponent do
  use RiichiAdvancedWeb, :live_component
  import RiichiAdvancedWeb.Translations

  def mount(socket) do
    socket = assign(socket, :state, nil)
    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class={["yaku-container", "yaku-#{@ruleset}"]}>
      <form class="yaku-options-container" :if={Map.has_key?(assigns, :available_seats)} phx-change="options_changed">
        <%= pt(@lang, "Label for a dropdown.", "Seat") %>:
        <select name="seat">
          <% seat_num = Enum.find_index(@available_seats, & &1 == @seat) %>
          <%= for {seat, i} <- Enum.with_index(@available_seats) do %>
            <%= if i == seat_num do %>
              <option value={seat} selected><%= dpt(@lang, "Display name of a directional player seat position.", Atom.to_string(seat)) %></option>
            <% else %>
              <option value={seat}><%= dpt(@lang, "Display name of a directional player seat position.", Atom.to_string(seat)) %></option>
            <% end %>
          <% end %>
        </select>
        <%= pt(@lang, "Label for a dropdown.", "Round") %>:
        <select name="round">
          <% round_num = div(@kyoku, length(@available_seats)) %>
          <%= for {seat, i} <- Enum.with_index([:east, :south, :west, :north]) do %>
            <%= if i == round_num do %>
              <option value={seat} selected><%= dpt(@lang, "Display name of a directional player seat position.", Atom.to_string(seat)) %></option>
            <% else %>
              <option value={seat}><%= dpt(@lang, "Display name of a directional player seat position.", Atom.to_string(seat)) %></option>
            <% end %>
          <% end %>
        </select>
        <%= pt(@lang, "Label for a dropdown.", "Pot") %>:
        <input type="text" name="pot" value={@pot}>
        <%= pt(@lang, "Label for a dropdown.", "Honba") %>:
        <input type="text" name="honba" value={@honba}>
      </form>
      <%= if @minipoint_name != nil do %>
        <span class="yaku-bottom-minipoint-name"><%= dpt(@lang, "Name of a score denomination.", @minipoint_name) %></span>
        <input phx-blur="change_minipoints_value" name="minipoints-value" type="number" value={@minipoints} onclick="this.select();">
      <% else %>
        <input name="minipoints-value" type="hidden" value={@minipoints}>
      <% end %>
      <div class="yaku-header-container" :if={Map.has_key?(assigns, :available_seats)}>
        <%= pt(@lang, "Label for a list of toggleable yaku.", "Select any of the yaku below to add it to the score.") %>
      </div>
      <div class="yaku-inner-container">
        <%= for {list_name, yakus} <- @yaku |> Enum.group_by(& &1.list_name) |> Enum.sort_by(fn {list_name, _yaku} -> Enum.find_index(@yaku_list_names, & &1 == list_name) end) do %>
          <div class="yaku-list-name" :if={list_name}><%= list_name %></div>
          <div class="yaku-list-spacer"></div>
          <%= for %{name: yaku_name, desc: desc, value: value, value_name: value_name, selected: selected, index: index} <- yakus do %>
            <input id={"#{@ruleset}-#{yaku_name}-#{index}"} name={"#{@ruleset}-#{yaku_name}-#{index}"} type="checkbox" phx-click="toggle_yaku" phx-value-index={index} phx-value-selected={if selected do "true" else "false" end} checked={selected}>
            <label for={"#{@ruleset}-#{yaku_name}-#{index}"} title={dpt(@lang, "Description of a yaku.", desc)} data-name={dpt(@lang, "Name of a yaku.", yaku_name)} tabindex={index} class="yaku-button">
              <%= dpt(@lang, "Name of a yaku.", yaku_name) %>
              (
              <form phx-change="change_yaku_value" phx-value-index={index}>
                <input name="yaku-value" type="number" value={print_value(value)} onclick="this.select();" style={"--width: #{print_value(value) |> String.length()};"}>
              </form>&nbsp;<%= dpt(@lang, "Name of a score denomination.", value_name) %>
              )
            </label>
          <% end %>
          <div class="yaku-list-spacer"></div>
        <% end %>
      </div>
    </div>
    """
  end

  def print_value(value) do
    cond do
      is_number(value) -> "#{value}"
      is_list(value) ->
        case Enum.at(value, 0) do
          v when is_number(v) -> "#{v}"
          _ -> "0"
        end
      is_binary(value) -> "0"
      true -> value
    end
  end

end
