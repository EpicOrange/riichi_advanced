defmodule RiichiAdvancedWeb.RoomLive do
  alias RiichiAdvanced.RoomState.Room
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.Utils
  use RiichiAdvancedWeb, :live_view
  import RiichiAdvancedWeb.GameComponents
  import RiichiAdvancedWeb.GameModalComponents
  import RiichiAdvancedWeb.Translations

  def mount(params, session, socket) do
    socket = socket
    |> assign(:session_id, session["session_id"])
    |> assign(:room_code, params["room_code"])
    |> assign(:ruleset, params["ruleset"])
    |> assign(:display_name, params["ruleset"])
    |> assign(:starting_seat, params["seat"] |> case do
        "east"  -> :east
        "south" -> :south
        "west"  -> :west
        "north" -> :north
        _       -> nil
      end)
    |> assign(:nickname, Map.get(params, "nickname", ""))
    |> assign(:from, Map.get(params, "from", nil))
    |> assign(:players, %{east: nil, south: nil, west: nil, north: nil})
    |> assign(:room_state, nil)
    |> assign(:messages, [])
    |> assign(:messages_state, nil)
    |> assign(:symbols, %{east: "東", south: "南", west: "西", north: "北"})
    |> assign(:state, %Room{})
    |> assign(:ruleset_json, "{}")
    |> assign(:root_pid, socket.root_pid)
    |> assign(:room_settings_toggle, false)
    if connected?(socket) do
      # start a new room process, if it doesn't exist already
      room_spec = {RiichiAdvanced.RoomSupervisor, room_code: socket.assigns.room_code, ruleset: socket.assigns.ruleset, name: Utils.via_registry("room", socket.assigns.ruleset, socket.assigns.room_code)}
      room_state = case DynamicSupervisor.start_child(RiichiAdvanced.RoomSessionSupervisor, room_spec) do
        {:ok, _pid} ->
          IO.puts("Starting room session #{socket.assigns.room_code}")
          [{room_state, _}] = Utils.registry_lookup("room_state", socket.assigns.ruleset, socket.assigns.room_code)
          room_state
        {:error, {:shutdown, error}} ->
          IO.puts("Error when starting room session #{socket.assigns.room_code}")
          IO.inspect(error)
          nil
        {:error, {:already_started, _pid}} ->
          IO.puts("Already started room session #{socket.assigns.room_code}")
          [{room_state, _}] = Utils.registry_lookup("room_state", socket.assigns.ruleset, socket.assigns.room_code)
          room_state
      end
      # subscribe to state updates
      Phoenix.PubSub.subscribe(RiichiAdvanced.PubSub, socket.assigns.ruleset <> "-room:" <> socket.assigns.room_code)
      # init a new player and get the current state
      [state] = GenServer.call(room_state, {:new_player, socket.root_pid, socket.assigns.session_id, socket.assigns.nickname})
      socket = socket
      |> assign(:room_state, room_state)
      |> assign(:state, state)

      # fetch messages
      messages_init = RiichiAdvanced.MessagesState.link_player_socket(socket.root_pid, socket.assigns.session_id)
      socket = if Map.has_key?(messages_init, :messages_state) do
        socket = assign(socket, :messages_state, messages_init.messages_state)
        # subscribe to message updates
        Phoenix.PubSub.subscribe(RiichiAdvanced.PubSub, "messages:" <> socket.assigns.session_id)
        GenServer.cast(messages_init.messages_state, {:add_message, [
          %{
            text: "Entered room %{room_code} for variant %{ruleset}",
            vars: %{
              room_code: {:text, socket.assigns.room_code, %{bold: true}},
              ruleset: {:text, socket.assigns.ruleset, %{bold: true}}
            }
          }
        ]})
        socket
      else socket end

      # check if we're not already in a seat
      if not Enum.any?(state.available_seats, fn seat -> get_in(state.seats[seat].session_id) == socket.assigns.session_id end) do
        # try to sit in seat given by url param, if available, otherwise first available seat
        starting_seat = Map.get(socket.assigns, :starting_seat)
        starting_seat = if starting_seat == nil do Enum.find(state.available_seats, fn seat -> state.seats[seat] == nil end) else starting_seat end
        if starting_seat in state.available_seats and state.seats[starting_seat] == nil do
          GenServer.cast(socket.assigns.room_state, {:sit, socket.assigns.session_id, starting_seat})
        end
      end

      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  def render(assigns) do
    ~H"""
    <div id="container" class="room" phx-hook="ClickListener">
      <header>
        <div class="room-header-title"><%= dpt(@lang, "Name of a mahjong ruleset.", @state.display_name) %></div>
        <div class="room-header-bottom">
          <div class="room-code-container">
            <%= for tile <- String.split(@room_code, ",") do %>
              <div class={["tile", tile]}></div>
            <% end %>
            <div class="room-code-text"><%= pt(@lang, "Label for a room code.", "Room code") %></div>
          </div>
          <div class="room-link-container">
            <% link = url(~p"/room/#{@ruleset}/#{@room_code}") %>
            <button id="copy-room-link" phx-hook="CopyRoomLinkButton" data-url={link} data-ruleset={@ruleset} data-copied-text={pt(@lang, "Label for a 'copy link' button.", "Copied!")}><%= pt(@lang, "Label for a 'copy link' button.", "Copy link") %></button>
            <span class="room-link"><%= link %></span>
          </div>
          <div class={["room-header-right", @lang]}>
            <div class="tutorial-container">
              <a class="rules-link" href={@state.tutorial_link} target="_blank" :if={@state.tutorial_link != nil}>
                <%= if @ruleset == "custom" do %>
                  <%= pt(@lang, "Label for a link to game rules.", "Documentation") %>
                <% else %>
                  <%= pt(@lang, "Label for a link to game rules.", "Rules") %>
                <% end %>
                <svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" fill="none" viewBox="0 0 24 24">
                  <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 19V4a1 1 0 0 1 1-1h12a1 1 0 0 1 1 1v13H7a2 2 0 0 0-2 2Zm0 0a2 2 0 0 0 2 2h12M9 3v14m7 0v4"/>
                </svg>
              </a>
              <a class="tutorials-link" href={~p"/tutorial/#{@ruleset}?nickname=#{@nickname}&lang=#{@lang}"} target="_blank" :if={@ruleset != "custom"}>
                <%= pt(@lang, "Label for a link to game tutorials.", "Tutorials") %>
                <svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" fill="none" viewBox="0 0 24 24">
                  <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 19V4a1 1 0 0 1 1-1h12a1 1 0 0 1 1 1v13H7a2 2 0 0 0-2 2Zm0 0a2 2 0 0 0 2 2h12M9 3v14m7 0v4"/>
                </svg>
              </a>
            </div>
            <label for="room-settings-toggle" class="room-settings-toggle">
              <%= pt(@lang, "Label for a button that opens a menu when clicked.", "Room settings") %>
              <svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" fill="none" viewBox="0 0 24 24">
                <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 13v-2a1 1 0 0 0-1-1h-.757l-.707-1.707.535-.536a1 1 0 0 0 0-1.414l-1.414-1.414a1 1 0 0 0-1.414 0l-.536.535L14 4.757V4a1 1 0 0 0-1-1h-2a1 1 0 0 0-1 1v.757l-1.707.707-.536-.535a1 1 0 0 0-1.414 0L4.929 6.343a1 1 0 0 0 0 1.414l.536.536L4.757 10H4a1 1 0 0 0-1 1v2a1 1 0 0 0 1 1h.757l.707 1.707-.535.536a1 1 0 0 0 0 1.414l1.414 1.414a1 1 0 0 0 1.414 0l.536-.535 1.707.707V20a1 1 0 0 0 1 1h2a1 1 0 0 0 1-1v-.757l1.707-.708.536.536a1 1 0 0 0 1.414 0l1.414-1.414a1 1 0 0 0 0-1.414l-.535-.536.707-1.707H20a1 1 0 0 0 1-1Z"/>
                <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z"/>
              </svg>
            </label>
          </div>
        </div>
      </header>
      <input id="room-settings-toggle" type="checkbox" phx-update="ignore" phx-click="room_settings_toggled">
      <div class="room-settings">
        <%= if @ruleset == "custom" do %>
          <div class="mods-title"><%= pt(@lang, "Header for a textarea.", "Ruleset") %></div>
          <div class="custom-json">
            <.live_component module={RiichiAdvancedWeb.CollaborativeTextareaComponent} id="custom-json-textarea" ruleset={@ruleset} room_code={@room_code} room_state={@room_state} />
          </div>
        <% else %>
          <%= if Enum.empty?(@state.presets) do %>
            <input type="radio" id="presets-tab" name="room-settings-tab" phx-update="ignore">
            <label for="presets-tab" class="room-tab-title"><%= pt(@lang, "Name of a tab in a game settings menu.", "Rulesets") %></label>
            <input type="radio" id="mods-tab" name="room-settings-tab" checked phx-update="ignore">
            <label for="mods-tab" class="room-tab-title"><%= pt(@lang, "Name of a tab in a game settings menu.", "Mods") %></label>
          <% else %>
            <input type="radio" id="presets-tab" name="room-settings-tab" checked phx-update="ignore">
            <label for="presets-tab" class="room-tab-title"><%= pt(@lang, "Name of a tab in a game settings menu.", "Rulesets") %></label>
            <input type="radio" id="mods-tab" name="room-settings-tab" phx-update="ignore">
            <label for="mods-tab" class="room-tab-title"><%= pt(@lang, "Name of a tab in a game settings menu.", "Mods") %></label>
          <% end %>
          <input type="radio" id="config-tab" name="room-settings-tab" phx-update="ignore">
          <label for="config-tab" class="room-tab-title"><%= pt(@lang, "Name of a tab in a game settings menu.", "Config") %></label>
          <div class="presets">
            <%= for {preset, i} <- Enum.with_index(@state.presets) do %>
              <%= if preset_selection_is?(@state, i) do %>
                <input type="radio" id={"preset-#{i}"} name="presets" checked phx-click="set_preset" phx-value-index={i}>
              <% else %>
                <input type="radio" id={"preset-#{i}"} name="presets" phx-click="set_preset" phx-value-index={i}>
              <% end %>
              <label for={"preset-#{i}"} class="presets-title"><%= dpt(@lang, "Name of a game mod preset (a collection of mods describing a ruleset).", preset["display_name"]) %>
                <%= if preset_selection_is?(@state, i) and not Enum.empty?(preset["subvariants"]) do %>
                  <form class="preset-dropdown" phx-change="set_preset" phx-value-index={i}>
                    <select name="preset_dropdown">
                      <%= for {subvariant, j} <- Enum.with_index(preset["subvariants"]) do %>
                        <%= if preset_selection_is?(@state, i, j) do %>
                          <option value={j} selected><%= dpt(@lang, "Name of a game mod preset (a collection of mods describing a ruleset).", to_string(subvariant["display_name"])) %></option>
                        <% else %>
                          <option value={j}><%= dpt(@lang, "Name of a game mod preset (a collection of mods describing a ruleset).", to_string(subvariant["display_name"])) %></option>
                        <% end %>
                      <% end %>
                    </select>
                  </form>
                <% end %>
              </label>
            <% end %>
          </div>
          <.mod_selection lang={@lang} ruleset={@ruleset} mods={@state.mods} categories={@state.categories} />
          <div class="config">
            <.live_component module={RiichiAdvancedWeb.CollaborativeTextareaComponent} id="config-textarea" ruleset={@ruleset} room_code={@room_code} room_state={@room_state} />
          </div>
        <% end %>
      </div>
      <div class="seats">
        <%= for seat <- @state.available_seats do %>
          <div class={["player-slot", @state.seats[seat] != nil && "filled"]}>
          <div class="player-slot-label"><%= @symbols[seat] %></div>
          <%= if @state.seats[seat] != nil do %>
            <%= if @state.seats[seat].session_id == @session_id do %>
              <div class="player-slot-name" phx-cancellable-click="get_up"><%= @state.seats[seat].nickname %></div>
              <button class="player-slot-button" phx-cancellable-click="get_up">–</button>
            <% else %>
              <%= if @state.seats[seat].nickname == nil do %>
                <div class="player-slot-name"><%= pt(@lang, "Label appearing after a player name indicating that the player has disconnected.", "&lt;disconnected&gt;") %></div>
              <% else %>
                <div class="player-slot-name"><%= @state.seats[seat].nickname %></div>
              <% end %>
            <% end %>
          <% else %>
            <div class="player-slot-name empty" phx-cancellable-click="sit" phx-value-seat={seat}><%= pt(@lang, "Label for an empty seat in a game room.", "Empty") %></div>
          <% end %>
          </div>
        <% end %>
        <div class="room-toggles">
          <input id="shuffle-seats" type="checkbox" phx-click="shuffle_seats_toggled" phx-value-enabled={if @state.shuffle do "true" else "false" end} checked={@state.shuffle}>
          <label for="shuffle-seats" class="shuffle-seats"><%= pt(@lang, "Button text for a toggleable setting in a game room.", "Shuffle seats on start?") %></label>
          <input id="private-toggle" type="checkbox" phx-click="private_toggled" phx-value-enabled={if @state.private do "true" else "false" end} checked={not @state.private}>
          <label for="private-toggle" class="private-toggle-label">
            <%= if @state.private do %>
              <%= pt(@lang, "Button text for a toggleable setting in a game room.", "Private") %>
              &nbsp;
              <svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" fill="none" viewBox="0 0 24 24">
                <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 14v3m-3-6V7a3 3 0 1 1 6 0v4m-8 0h10a1 1 0 0 1 1 1v7a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1v-7a1 1 0 0 1 1-1Z"/>
              </svg>
            <% else %>
              <%= pt(@lang, "Button text for a toggleable setting in a game room.", "Public") %>
              &nbsp;
              <svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" fill="none" viewBox="0 0 24 24">
                <path stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 14v3m4-6V7a3 3 0 1 1 6 0v4M5 11h10a1 1 0 0 1 1 1v7a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1v-7a1 1 0 0 1 1-1Z"/>
              </svg>
            <% end %>
          </label>
        </div>
        <%= if not Enum.all?(@state.seats, fn {_seat, player} -> player == nil end) do %>
          <%= cond do %>
            <% @state.starting -> %>
              <button class="start-game-button">
                <%= pt(@lang, "Button text for entering a game.", "Starting game...") %>
              </button>
            <% @state.disabled and Enum.any?(@state.available_seats, fn seat -> get_in(@state.seats[seat].session_id) == @session_id end) -> %>
              <button class="start-game-button" phx-cancellable-click="start_game">
                <%= pt(@lang, "Button text for entering a game.", "Join game in progress") %>
              </button>
            <% @state.disabled -> %>
              <button class="start-game-button" phx-cancellable-click="start_game">
                <%= pt(@lang, "Button text for entering a game.", "View game in progress") %>
              </button>
            <% true -> %>
              <button class="start-game-button" phx-cancellable-click="start_game">
                <%= pt(@lang, "Button text for entering a game.", "Start game") %>
                <%= if nil in Map.values(@state.seats) do %>
                <%= pt(@lang, "Button text for entering a game.", "(with AI)") %>
                <% end %>
              </button>
          <% end %>
        <% end %>
      </div>
      <.live_component module={RiichiAdvancedWeb.TipsComponent} id="tips-component" lang={@lang} root_pid={@root_pid} />
      <.live_component module={RiichiAdvancedWeb.RulesPopoverComponent} id="rules-popover" rules_text={@state.rules_text} rules_text_order={@state.rules_text_order} lang={@lang} />
      <.error_window lang={@lang} error={@state.error} client_settings={@client_settings} :if={@state.error != nil}/>
      <div class="top-right-container">
        <.menu_buttons lang={@lang} back_button={if @room_settings_toggle do "room-settings-toggle" else true end} client_settings={@client_settings}/>
      </div>
      <.live_component module={RiichiAdvancedWeb.MessagesComponent} id="messages" messages={@messages} messages_state={@messages_state} lang={@lang} />
      <div class="ruleset">
        <div class="ruleset-text"><%= pt(@lang, "Header for a textarea.", "Ruleset:") %></div>
        <textarea readonly><%= @ruleset_json %></textarea>
      </div>
    </div>
    """
  end

  def preset_selection_is?(state, k, l \\ nil) do
    case state.selected_preset_ix do
      {i, j} -> i == k and (l == nil or j == l)
      _ -> false
    end
  end

  def handle_event("back", _assigns, socket) do
    mods = GenServer.call(socket.assigns.room_state, :export_mods)
    socket = push_event(socket, "save-mods", %{key: "auto", ruleset: socket.assigns.ruleset, mods: mods})
    socket = push_event(socket, "left-page", %{})
    socket = case socket.assigns.from do
      "lobby" -> push_navigate(socket, to: ~p"/lobby/#{socket.assigns.ruleset}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
      "learn" -> push_navigate(socket, to: ~p"/tutorial/#{socket.assigns.ruleset}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
      _       -> push_navigate(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&ruleset=#{socket.assigns.ruleset}")
    end
    {:noreply, socket}
  end

  def handle_event("double_clicked", _assigns, socket) do
    {:noreply, socket}
  end

  def handle_event("right_clicked", _assigns, socket) do
    {:noreply, socket}
  end

  def handle_event("sit", %{"seat" => seat}, socket) do
    seat = case seat do
      "south" -> :south
      "west"  -> :west
      "north" -> :north
      _       -> :east
    end
    GenServer.cast(socket.assigns.room_state, {:sit, socket.assigns.session_id, seat})
    {:noreply, socket}
  end

  def handle_event("get_up", _assigns, socket) do
    GenServer.cast(socket.assigns.room_state, {:get_up, socket.assigns.session_id})
    {:noreply, socket}
  end

  def handle_event("private_toggled", %{"enabled" => enabled}, socket) do
    enabled = enabled == "true"
    GenServer.cast(socket.assigns.room_state, {:toggle_private, not enabled})
    {:noreply, socket}
  end

  def handle_event("shuffle_seats_toggled", %{"enabled" => enabled}, socket) do
    enabled = enabled == "true"
    GenServer.cast(socket.assigns.room_state, {:toggle_shuffle_seats, not enabled})
    {:noreply, socket}
  end

  def handle_event("room_settings_toggled", assigns, socket) do
    enabled = Map.get(assigns, "value") == "on"
    socket = assign(socket, :room_settings_toggle, enabled)
    {:noreply, socket}
  end

  def handle_event("set_preset", %{"index" => ix} = assigns, socket) do
    ix = String.to_integer(ix)
    ix = if Map.has_key?(assigns, "preset_dropdown") do
     {ix, String.to_integer(assigns["preset_dropdown"])}
    else {ix, 0} end
    GenServer.cast(socket.assigns.room_state, {:set_preset, ix})
    {:noreply, socket}
  end

  def handle_event("start_game", _assigns, socket) do
    GenServer.cast(socket.assigns.room_state, :start_game)
    {:noreply, socket}
  end
  

  def handle_event(_event, _assigns, socket) do
    {:noreply, socket}
  end

  def vacate_room(socket) do
    seat = cond do
      :east  in socket.assigns.state.available_seats and get_in(socket.assigns.state.seats.east.id)  == socket.assigns.session_id -> :east
      :south in socket.assigns.state.available_seats and get_in(socket.assigns.state.seats.south.id) == socket.assigns.session_id -> :south
      :west  in socket.assigns.state.available_seats and get_in(socket.assigns.state.seats.west.id)  == socket.assigns.session_id -> :west
      :north in socket.assigns.state.available_seats and get_in(socket.assigns.state.seats.north.id) == socket.assigns.session_id -> :north
      true                                      -> :spectator
    end
    mods = GenServer.call(socket.assigns.room_state, :export_mods)
    socket = push_event(socket, "save-mods", %{key: "auto", ruleset: socket.assigns.ruleset, mods: mods})
    socket = push_event(socket, "left-page", %{})
    push_navigate(socket, to: ~p"/game/#{socket.assigns.ruleset}/#{socket.assigns.room_code}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&seat=#{seat}")
  end

  def handle_info(%{topic: topic, event: "state_updated", payload: %{"state" => state}}, socket) do
    if topic == (socket.assigns.ruleset <> "-room:" <> socket.assigns.room_code) do
      socket = assign(socket, :state, state)
      socket = if state.started do vacate_room(socket) else socket end
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info(%{topic: topic, event: "rules_updated", payload: %{"rules_ref" => rules_ref}}, socket) do
    if topic == (socket.assigns.ruleset <> "-room:" <> socket.assigns.room_code) do
      {:noreply, assign(socket, :ruleset_json, Rules.get(rules_ref, :ruleset_json, "{}"))}
    else
      {:noreply, socket}
    end
  end

  def handle_info(%{topic: topic, event: "vacate_room", payload: _}, socket) do
    if topic == (socket.assigns.ruleset <> "-room:" <> socket.assigns.room_code) do
      {:noreply, vacate_room(socket)}
    else
      {:noreply, socket}
    end
  end

  def handle_info(%{topic: topic, event: "textarea_updated", payload: %{"from_version" => from_version, "version" => version, "uuids" => uuids, "deltas" => deltas}}, socket) do
    if topic == (socket.assigns.ruleset <> "-room:" <> socket.assigns.room_code) do
      socket = push_event(socket, "apply-delta", %{from_version: from_version, version: version, uuids: uuids, deltas: deltas})
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info(%{topic: topic, event: "messages_updated", payload: %{"state" => state}}, socket) do
    if topic == "messages:" <> socket.assigns.session_id do
      socket = assign(socket, :messages, state.messages)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end
end
