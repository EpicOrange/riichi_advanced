defmodule RiichiAdvancedWeb.TutorialMenuLive do
  alias RiichiAdvanced.GameState.Actions, as: Actions
  alias RiichiAdvanced.GameState.Game, as: Game
  alias RiichiAdvanced.GameState.Player, as: Player
  alias RiichiAdvanced.GameState.Rules, as: Rules
  alias RiichiAdvanced.LobbyState, as: LobbyState
  alias RiichiAdvanced.LobbyState.Lobby, as: Lobby
  alias RiichiAdvanced.Constants, as: Constants
  alias RiichiAdvanced.ModLoader.ModState, as: ModState
  alias RiichiAdvanced.Utils, as: Utils
  use RiichiAdvancedWeb, :live_view
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import RiichiAdvancedWeb.GameComponents
  import RiichiAdvancedWeb.Translations

  def mount(params, session, socket) do
    socket = socket
    |> assign(:session_id, session["session_id"])
    |> assign(:messages, [])
    |> assign(:messages_state, nil)
    |> assign(:ruleset, params["ruleset"])
    |> assign(:nickname, Map.get(params, "nickname", ""))
    |> assign(:display_name, params["ruleset"])
    |> assign(:available_tutorials, Map.get(Constants.tutorials(), params["ruleset"], []))
    |> assign(:clicked_index, nil)
    |> assign(:state, %Game{
      winners: %{east: %{}},
      winner_seats: [:east],
      winner_index: 0,
      timer: -1,
      players: Map.new([:east, :south, :west, :north], fn seat -> {seat, %Player{}} end),
      available_seats: [:east, :south, :west, :north],
      game_active: true,
      turn: :east,
      marking: Map.new([:east, :south, :west, :north], fn seat -> {seat, []} end),
    })

    ruleset_json = ModState.load_ruleset(socket.assigns.ruleset) |> ModState.extract_json()
    rules_ref =
      case Rules.load_rules(ruleset_json, socket.assigns.ruleset) do
        {:ok, rules_ref} -> rules_ref
        {:error, msg}    ->
          IO.puts("Erroring json:")
          IO.inspect(ruleset_json)
          IO.puts(msg)
          nil
      end
    socket = assign(socket, :rules_ref, rules_ref)
    
    state = socket.assigns.state
    |> Map.put(:rules_ref, rules_ref)
    |> Map.put(:rules_text, %{})
    |> Map.put(:rules_text_order, [])
    |> Map.put(:players, Map.new([:east, :south, :west, :north], fn seat -> {seat, %Player{}} end))
    |> Actions.trigger_event("after_initialization", %{seat: :east}) # to populate rules tabs
    socket = assign(socket, :state, state)
    socket = assign(socket, :rules_text, state.rules_text)
    socket = assign(socket, :rules_text_order, state.rules_text_order)

    # parse the ruleset to get its display name
    socket = assign(socket, :display_name, Rules.get(rules_ref, "display_name", socket.assigns.display_name))

    messages_init = RiichiAdvanced.MessagesState.link_player_socket(socket.root_pid, socket.assigns.session_id)
    socket = if Map.has_key?(messages_init, :messages_state) do
      socket = assign(socket, :messages_state, messages_init.messages_state)
      # subscribe to message updates
      Phoenix.PubSub.subscribe(RiichiAdvanced.PubSub, "messages:" <> socket.assigns.session_id)
      GenServer.cast(messages_init.messages_state, :poll_messages)
      socket
    else socket end

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div id="container" phx-hook="ClickListener">
      <header class="tutorial-menu-header">
        <h3><%= pt(@lang, "Header title for a list of tutorials.", "Tutorials for ruleset:") %> <b><%= dpt(@lang, "Name of a mahjong ruleset.", @display_name) %></b></h3>
      </header>
      <div class="tutorial-menu-container">
        <%= if Enum.empty?(@available_tutorials) do %>
          <%= pt(@lang, "Text for a tutorial listing.", "Sorry, there are currently no tutorials for this ruleset!") %>
          <br/>
          <%= pt(@lang, "Text for a tutorial listing.", "Hit the back button to return to the main menu.") %>
          <div class="tutorial-menu-buttons">
            <button phx-cancellable-click="create_tutorial">
              <%= pt(@lang, "Text for a button to enter a custom tutorial menu.", "Create your own tutorial!") %>
            </button>
          </div>
        <% else %>
          <div class="tutorial-menu-buttons">
            <button phx-cancellable-click="goto_tutorial" phx-value-index={i} phx-value-sequence={sequence} phx-value-seat={seat} :for={{{sequence, name, seat}, i} <- Enum.with_index(@available_tutorials)}>
              <%= pt(@lang, "Clickable button text for a tutorial.", "Tutorial") %> <%= i + 1 %>:
              <%= if @clicked_index == Integer.to_string(i) do %> <%= pt(@lang, "Text for a button pending a response.", "Loading...") %> <% else %> <%= dpt(@lang, "Display name of a tutorial.", name) %> <% end %>
            </button>
            <button phx-cancellable-click="create_tutorial">
              <%= pt(@lang, "Clickable button text for a tutorial.", "Create your own tutorial!") %>
            </button>
          </div>
        <% end %>
        <.live_component module={RiichiAdvancedWeb.RulesPopoverComponent} id="rules-popover" rules_text={@state.rules_text} rules_text_order={@state.rules_text_order} lang={@lang} />
      </div>
      <footer class="tutorial-menu-footer">
        <button phx-cancellable-click="play_game">
          <%= pt(@lang, "Button text that is followed by the name of a mahjong ruleset.", "Play") %> <%= dpt(@lang, "Name of a mahjong ruleset", @display_name) %>!
        </button>
      </footer>
      <div class="top-right-container">
        <.menu_buttons lang={@lang} back_button={true} client_settings={@client_settings}/>
      </div>
      <.live_component module={RiichiAdvancedWeb.MessagesComponent} id="messages" messages={@messages} messages_state={@messages_state} lang={@lang} />
      <div class="ruleset">
        <div class="ruleset-text"><%= pt(@lang, "Header for a textarea.", "Ruleset:") %></div>
        <textarea readonly><%= Rules.get(@rules_ref, :ruleset_json) %></textarea>
      </div>
    </div>
    """
  end

  def handle_event("back", _assigns, socket) do
    socket = push_navigate(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&ruleset=#{socket.assigns.ruleset}")
    {:noreply, socket}
  end

  def handle_event("double_clicked", _assigns, socket) do
    {:noreply, socket}
  end

  def handle_event("right_clicked", _assigns, socket) do
    {:noreply, socket}
  end
  
  def handle_event("goto_tutorial", %{"sequence" => sequence, "seat" => seat, "index" => i}, socket) do
    socket = assign(socket, :clicked_index, i)
    send(self(), {:goto_tutorial, sequence, seat})
    {:noreply, socket}
  end
  
  def handle_event("play_game", _assigns, socket) do
    ruleset = socket.assigns.ruleset
    # get all running session ids for this ruleset
    room_codes = DynamicSupervisor.which_children(RiichiAdvanced.RoomSessionSupervisor)
    |> Enum.flat_map(fn {_, pid, _, _} -> Registry.keys(:game_registry, pid) end)
    |> Enum.filter(fn name -> String.starts_with?(name, "room-#{ruleset}-") end)
    |> Enum.map(fn name -> String.replace_prefix(name, "room-#{ruleset}-", "") end)
    # check if there are any public rooms of this ruleset
    # if not, skip the lobby and go directly to making a new table
    has_public_room = Enum.any?(room_codes, fn room_code -> 
      [{room_state_pid, _}] = Utils.registry_lookup("room_state", ruleset, room_code)
      room_state = GenServer.call(room_state_pid, :get_state)
      not room_state.private
    end)
    socket = if has_public_room do
      push_navigate(socket, to: ~p"/lobby/#{ruleset}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
    else
      {:ok, _, room_code} = LobbyState.create_room(%Lobby{ruleset: ruleset})
      push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&from=learn")
    end
    {:noreply, socket}
  end
  
  def handle_event("create_tutorial", _assigns, socket) do
    socket = push_navigate(socket, to: ~p"/tutorial_creator?ruleset=#{socket.assigns.ruleset}&from=#{socket.assigns.ruleset}&nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
    {:noreply, socket}
  end


  def handle_event(_event, _assigns, socket) do
    {:noreply, socket}
  end

  def handle_info({:goto_tutorial, sequence, seat}, socket) do
    socket = push_navigate(socket, to: ~p"/tutorial/#{socket.assigns.ruleset}/#{sequence}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&seat=#{seat}")
    {:noreply, socket}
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
