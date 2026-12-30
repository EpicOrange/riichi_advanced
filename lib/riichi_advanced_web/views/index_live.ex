defmodule RiichiAdvancedWeb.IndexLive do
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.LobbyState
  alias RiichiAdvanced.LobbyState.Lobby
  alias RiichiAdvanced.Utils
  use RiichiAdvancedWeb, :live_view
  import RiichiAdvancedWeb.GameComponents
  import RiichiAdvancedWeb.IndexComponents
  import RiichiAdvancedWeb.Translations

  def mount(params, session, socket) do
    socket = socket
    |> assign(:session_id, session["session_id"])
    |> assign(:nickname, Map.get(params, "nickname", ""))
    |> assign(:client_settings, %{})
    |> assign(:ruleset, Map.get(params, "ruleset", "riichi"))
    |> assign(:messages, [])
    |> assign(:messages_state, nil)
    |> assign(:show_room_code_buttons, false)
    |> assign(:room_code, [])
    |> assign(:version, Constants.version())
    |> assign(:log_id, "")
    |> assign(:error_message, nil)
    messages_init = RiichiAdvanced.MessagesState.link_player_socket(socket.root_pid, socket.assigns.session_id)
    socket = if Map.has_key?(messages_init, :messages_state) do
      socket = assign(socket, :messages_state, messages_init.messages_state)
      # subscribe to message updates
      Phoenix.PubSub.subscribe(RiichiAdvanced.PubSub, "messages:" <> socket.assigns.session_id)
      GenServer.cast(messages_init.messages_state, {:add_message, %{text: "Welcome to Riichi Advanced!"}})
      socket
    else socket end

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div id="container" phx-hook="ClickListener">
      <div id="index-page">
        <.index_page
          lang={@lang}
          client_settings={@client_settings}
          nickname={@nickname}
          ruleset={@ruleset}
          show_room_code_buttons={@show_room_code_buttons}
          version={@version} />
      </div>
      <div id="about-page" style="display: none">
        <.about_page
          lang={@lang}
          client_settings={@client_settings}
          version={@version} />
      </div>
      <div id="log-menu-page" style="display: none">
        <.log_menu_page
          lang={@lang}
          client_settings={@client_settings}
          log_id={@log_id}
          error_message={@error_message}
          version={@version} />
      </div>
      <div class="top-right-container">
        <.menu_buttons lang={@lang} client_settings={@client_settings}/>
      </div>
      <.live_component module={RiichiAdvancedWeb.MessagesComponent} id="messages" messages={@messages} messages_state={@messages_state} lang={@lang} />
    </div>
    """
  end

  def handle_event("back", _assigns, socket) do
    socket = push_navigate(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
    {:noreply, socket}
  end

  def handle_event("double_clicked", _assigns, socket), do: {:noreply, socket}
  def handle_event("right_clicked", _assigns, socket), do: {:noreply, socket}

  def handle_event("change_ruleset", %{"ruleset" => ruleset}, socket) do
    socket = assign(socket, :ruleset, ruleset)
    socket = push_patch(socket, to: ~p"/?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}&ruleset=#{ruleset}")
    {:noreply, socket}
  end

  def handle_event("toggle_show_room_code", _assigns, socket) do
    socket = assign(socket, :show_room_code_buttons, not socket.assigns.show_room_code_buttons)
    {:noreply, socket}
  end

  def handle_event("redirect", %{"ruleset" => ruleset, "nickname" => nickname} = params, socket) do
    if Map.has_key?(params, "play") do
      if socket.assigns.show_room_code_buttons do
        socket = if length(socket.assigns.room_code) == 3 do
          # enter private room, or create a new room
          room_code = Enum.join(socket.assigns.room_code, ",")
          case Registry.lookup(:game_registry, Utils.to_registry_name("room", ruleset, room_code)) do
            [_ | _] -> push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{nickname}&from=home")
            _ ->
              # try every ruleset
              ruleset = Constants.available_rulesets()
              |> Enum.map(&elem(&1, 0))
              |> Enum.find(&not Enum.empty?(Registry.lookup(:game_registry, Utils.to_registry_name("room", &1, room_code))))
              if ruleset != nil do
                send_update(RiichiAdvancedWeb.RoomCodeComponent, id: "room-code", room_code_error: :room_loading)
                push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{nickname}&from=home")
              else
                send_update(RiichiAdvancedWeb.RoomCodeComponent, id: "room-code", room_code_error: :room_not_found)
                socket
              end
          end
        else socket end
        {:noreply, socket}
      else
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
          push_navigate(socket, to: ~p"/lobby/#{ruleset}?nickname=#{nickname}&lang=#{socket.assigns.lang}")
        else
          {:ok, _, room_code} = LobbyState.create_room(%Lobby{ruleset: ruleset})
          push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{nickname}&from=home&lang=#{socket.assigns.lang}")
        end
        {:noreply, socket}
      end
    else
      # tutorial
      socket = if ruleset != "custom" do
        push_navigate(socket, to: ~p"/tutorial/#{ruleset}?nickname=#{nickname}&lang=#{socket.assigns.lang}")
      else socket end
      {:noreply, socket}
    end
  end
  def handle_event("redirect", %{"log_id" => log_id}, socket) do
    log_id = String.trim(log_id)
    # sanitize
    if Regex.match?(~r/^[0-9a-z\-]+$/, log_id) do
      # check if this log exists
      if File.exists?(Application.app_dir(:riichi_advanced, "/priv/logs/#{log_id}.json")) do
        socket = push_navigate(socket, to: ~p"/log/#{log_id}?nickname=#{socket.assigns.nickname}&lang=#{socket.assigns.lang}")
        {:noreply, socket}
      else
        socket = assign(socket, :error_message, pt(socket.assigns.lang, "Error message for the log viewer screen.", "Log %{log_id} does not exist!", %{log_id: log_id}))
        socket = assign(socket, :log_id, log_id)
        {:noreply, socket}
      end
    else
      socket = assign(socket, :error_message, pt(socket.assigns.lang, "Error message for the log viewer screen.", "Invalid log id!"))
      {:noreply, socket}
    end
  end
  def handle_event("redirect", _assigns, socket), do: {:noreply, socket}

  def handle_event("goto_scoringtest", _assigns, socket) do
    ruleset = if socket.assigns.ruleset == "custom" do "riichi" else socket.assigns.ruleset end
    socket = push_navigate(socket, to: ~p"/scoringtest?ruleset=#{ruleset}&lang=#{socket.assigns.lang}")
    {:noreply, socket}
  end

  def handle_event(_event, _assigns, socket) do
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

  def handle_info({:set_room_code, room_code}, socket) do
    socket = assign(socket, :room_code, room_code)
    {:noreply, socket}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

end
