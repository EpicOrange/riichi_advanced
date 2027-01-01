defmodule RiichiAdvancedWeb.IndexComponents do
  alias Phoenix.LiveView.JS
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.Utils
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  use RiichiAdvancedWeb, :verified_routes
  import Phoenix.LiveView
  import RiichiAdvancedWeb.RoomComponents
  import RiichiAdvancedWeb.Translations

  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :nickname, :any, required: true
  attr :ruleset, :any, required: true
  attr :show_room_code_buttons, :any, required: true
  attr :room_code_error, :any, required: true
  attr :version, :any, required: true
  def index_page(assigns) do
    ~H"""
    <div class="title">
      <div class="title-riichi">Riichi</div>
      <div class="title-advanced">Advanced</div>
      <div class="tile 8m"></div>
      <div class="tile 7z"></div>
    </div>
    <input type="checkbox" id="expand-checkbox" class="expand-checkbox for-rulesets" phx-update="ignore"/>
    <label for="expand-checkbox"/>
    <form class="ruleset-selection-form" phx-submit="redirect">
      <div class="ruleset-selection">
        <div class="ruleset-box riichi-ruleset-selection">
          <%= for {{ruleset, name, desc}, i} <- Enum.with_index(Constants.available_riichi_rulesets()) do %>
            <input type="radio" id={ruleset} name="ruleset" value={ruleset} checked={ruleset == @ruleset} phx-change="change_ruleset">
            <label for={ruleset} title={dpt(@lang, "Description of a mahjong ruleset.", desc)} data-name={dpt(@lang, "Name of a mahjong ruleset.", name)} tabindex={i}><%= dpt(@lang, "Name of a mahjong ruleset.", name) %></label>
          <% end %>
        </div>
        <div class="ruleset-box other-ruleset-selection">
          <%= for {{ruleset, name, desc}, i} <- Enum.with_index(Constants.available_other_rulesets()) do %>
            <input type="radio" id={ruleset} name="ruleset" value={ruleset} checked={ruleset == @ruleset} phx-change="change_ruleset">
            <label for={ruleset} title={dpt(@lang, "Description of a mahjong ruleset.", desc)} data-name={dpt(@lang, "Name of a mahjong ruleset.", name)} tabindex={i}><%= dpt(@lang, "Name of a mahjong ruleset.", name) %></label>
          <% end %>
        </div>
        <div class="ruleset-box unimplemented-selection">
          <b><%= pt(@lang, "Header for a list of mahjong variants.", "To be implemented:") %></b>
          <%= for {{ruleset, name, desc, link}, i} <- Enum.with_index(Constants.unimplemented_rulesets()) do %>
            <input type="radio" id={ruleset} name="ruleset" value={ruleset} disabled>
            <label for={ruleset} title={dpt(@lang, "Description of a mahjong ruleset.", desc)} data-name={dpt(@lang, "Name of a mahjong ruleset.", name)} tabindex={i}><a href={link} target="_blank"><%= dpt(@lang, "Name of a mahjong ruleset.", name) %></a></label>
          <% end %>
        </div>
      </div>
      <input class="nickname-input" type="text" name="nickname" placeholder={pt(@lang, "Placeholder text for an input field.", "Nickname (optional)")} value={@nickname || ""} />
      <div class="enter-buttons">
        <button name="play" type="submit"><%= pt(@lang, "Main menu button text.", "Play") %></button>
        <button name="tutorial" type="submit" :if={not @show_room_code_buttons}><%= pt(@lang, "Main menu button text.", "Tutorial") %></button>
        <button type="button" phx-cancellable-click="toggle_show_room_code">
          <%= if @show_room_code_buttons do %>
            <%= pt(@lang, "Main menu button text.", "Close") %>
          <% else %>
            <%= pt(@lang, "Main menu button text.", "Join private room") %>
          <% end %>
        </button>
      </div>
      <.room_code_component lang={@lang} room_code_error={@room_code_error} show_room_code_buttons={@show_room_code_buttons} />
    </form>
    <div class="index-version"><a href="https://github.com/EpicOrange/riichi_advanced/blob/main/CHANGELOG.md"><%= @version %></a></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#index-page") |> JS.show(to: "#about-page")}><%= pt(@lang, "Main menu button text.", "About") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced" target="_blank"><%= pt(@lang, "Main menu button text.", "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP" target="_blank"><%= pt(@lang, "Main menu button text.", "Discord") %></a></button>
      <button phx-click="goto_scoringtest"><%= pt(@lang, "Main menu button text.", "Scorer") %></button>
      <button phx-click={JS.hide(to: "#index-page") |> JS.show(to: "#log-menu-page")}><%= pt(@lang, "Main menu button text.", "Logs") %></button>
    </div>
    """
  end

  def goto_room_code(socket, %{"ruleset" => ruleset, "nickname" => nickname, "room-code" => room_code} = assigns) do
    if length(String.split(room_code, ",")) == 3 do
      # enter private room, or create a new room
      case Registry.lookup(:game_registry, Utils.to_registry_name("room", ruleset, room_code)) do
        [_ | _] -> push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{nickname}&from=#{Map.get(assigns, :from, "home")}")
        _ ->
          # try every ruleset
          ruleset = Constants.available_rulesets()
          |> Enum.map(&elem(&1, 0))
          |> Enum.find(&not Enum.empty?(Registry.lookup(:game_registry, Utils.to_registry_name("room", &1, room_code))))
          if ruleset != nil do
            socket = assign(socket, :room_code_error, :room_loading)
            socket = push_navigate(socket, to: ~p"/room/#{ruleset}/#{room_code}?nickname=#{nickname}&from=#{Map.get(assigns, :from, "home")}")
            socket
          else
            socket = assign(socket, :room_code_error, :room_not_found)
            socket
          end
      end
    else socket end
  end



  @beta_testers [
    "Hyperistic",
    "Nehalem",
    "モカ妹紅（MochaMoko）",
    "Sophie",
    "Anton00",
    "Glassy",
    "KlorofinMaster",
    "5𝔷ł𝔬𝔱𝔶𝔠𝔥-𝔨𝔲𝔫",
    "lorena.davletiar",
    "nilay",
    "tomato",
    "averyoriginalname",
    "schi",
    "stuf",
    "Miisuya",
    "#yuriaddict",
    "DragonRider JC",
    "Caballo",
    "GameRaccoon",
    "UltimateNeutrino",
    "GOAT^3",
    "BluePotion",
    "Buckwheat",
    "L_",
    "JustKidding",
  ]
  def beta_testers, do: @beta_testers
  @recent_updates [
    "(31 Dec 2026) Added Suzume-Jong.",
    "(30 Dec 2026) Added Operation Fortune preset for Mahjong Soul.",
    "(29 Dec 2026) Added Ryanhan Shibari mod.",
  ]
  def recent_updates, do: @recent_updates

  attr :client_settings, :any, required: true
  attr :lang, :any, required: true
  attr :version, :any, required: true
  def about_page(assigns) do
    assigns = assigns
    |> assign(:beta_testers, @beta_testers)
    |> assign(:recent_updates, @recent_updates)
    ~H"""
    <div class="title">
      <div class="title-riichi">Riichi</div>
      <div class="title-advanced">Advanced</div>
      <div class="tile 8m"></div>
      <div class="tile 7z"></div>
    </div>
    <form>
      <%= pt(@lang, "Body text of the 'about' page.", "Created by Dani in their spare time.") %>
      <%= pt(@lang, "Body text of the 'about' page.", "For more information, drop a message in our Discord!") %>
      <hr/>
      <b><%= pt(@lang, "Body text of the 'about' page.", "Most recent updates:") %></b>
      <ul class="recent_updates">
        <li :for={text <- recent_updates()}><%= text %></li>
      </ul>
      <hr/>
      <%= pt(@lang, "Body text of the 'about' page.", "Special thanks to our beta testers:") %>
      <ul class="beta-testers">
        <li :for={user <- Enum.shuffle(beta_testers())}><%= user %></li>
      </ul>
    </form>
    <div class="index-version"><%= @version %></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#about-page") |> JS.show(to: "#index-page")}><%= pt(@lang, "Main menu button text.", "Back") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced"><%= pt(@lang, "Main menu button text.", "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP"><%= pt(@lang, "Main menu button text.", "Discord") %></a></button>
      <button phx-click="goto_scoringtest"><%= pt(@lang, "Main menu button text.", "Scorer") %></button>
      <button phx-click={JS.hide(to: "#about-page") |> JS.show(to: "#log-menu-page")}><%= pt(@lang, "Main menu button text.", "Logs") %></button>
    </div>
    """
  end

  attr :client_settings, :any, required: true
  attr :lang, :any, required: true
  attr :log_id, :any, required: true
  attr :error_message, :any, required: true
  attr :version, :any, required: true
  def log_menu_page(assigns) do
    ~H"""
    <div class="title">
      <div class="title-riichi">Riichi</div>
      <div class="title-advanced">Advanced</div>
      <div class="tile 8m"></div>
      <div class="tile 7z"></div>
    </div>
    <form phx-submit="redirect">
      <input type="text" name="log_id" placeholder={pt(@lang, "Placeholder text for an input field.", "Log ID:")} value={@log_id}/>
      <br/>
      <%= if @error_message != nil do %>
        <div class="form-error"><%= @error_message %></div>
      <% end %>
      <button type="submit" class="enter-button"><%= pt(@lang, "Main menu button text.", "View log") %></button>
    </form>
    <div class="index-version"><%= @version %></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#log-menu-page") |> JS.show(to: "#about-page")}><%= pt(@lang, "Main menu button text.", "About") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced"><%= pt(@lang, "Main menu button text.", "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP"><%= pt(@lang, "Main menu button text.", "Discord") %></a></button>
      <button phx-click="goto_scoringtest"><%= pt(@lang, "Main menu button text.", "Scorer") %></button>
      <button phx-click={JS.hide(to: "#log-menu-page") |> JS.show(to: "#index-page")}><%= pt(@lang, "Main menu button text.", "Back") %></button>
    </div>
    """
  end

  def handle_index_event("toggle_show_room_code", _assigns, socket) do
    socket = assign(socket, :show_room_code_buttons, not socket.assigns.show_room_code_buttons)
    {:halt, socket}
  end

  def handle_index_event(_event, _assigns, socket), do: {:cont, socket}
end