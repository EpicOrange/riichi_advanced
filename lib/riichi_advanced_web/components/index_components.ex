defmodule RiichiAdvancedWeb.IndexComponents do
  alias Phoenix.LiveView.JS
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Marking
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.RoomState
  alias RiichiAdvanced.Utils
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import RiichiAdvancedWeb.GameComponents
  import RiichiAdvancedWeb.Translations

  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :nickname, :any, required: true
  attr :ruleset, :any, required: true
  attr :show_room_code_buttons, :any, required: true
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
            <label for={ruleset} title={dt(@lang, desc)} data-name={dt(@lang, name)} tabindex={i}><%= dt(@lang, name) %></label>
          <% end %>
        </div>
        <div class="ruleset-box other-ruleset-selection">
          <%= for {{ruleset, name, desc}, i} <- Enum.with_index(Constants.available_other_rulesets()) do %>
            <input type="radio" id={ruleset} name="ruleset" value={ruleset} checked={ruleset == @ruleset} phx-change="change_ruleset">
            <label for={ruleset} title={dt(@lang, desc)} data-name={dt(@lang, name)} tabindex={i}><%= dt(@lang, name) %></label>
          <% end %>
        </div>
        <div class="ruleset-box unimplemented-selection">
          <b><%= t(@lang, "To be implemented:") %></b>
          <%= for {{ruleset, name, desc, link}, i} <- Enum.with_index(Constants.unimplemented_rulesets()) do %>
            <input type="radio" id={ruleset} name="ruleset" value={ruleset} disabled>
            <label for={ruleset} title={dt(@lang, desc)} data-name={dt(@lang, name)} tabindex={i}><a href={link} target="_blank"><%= dt(@lang, name) %></a></label>
          <% end %>
        </div>
      </div>
      <input class="nickname-input" type="text" name="nickname" placeholder={t(@lang, "Nickname (optional)")} value={@nickname || ""} />
      <div class="enter-buttons">
        <button name="play" type="submit"><%= t(@lang, "Play") %></button>
        <button name="tutorial" type="submit" :if={not @show_room_code_buttons}><%= t(@lang, "Tutorial") %></button>
        <button type="button" phx-cancellable-click="toggle_show_room_code">
          <%= if @show_room_code_buttons do %>
            <%= t(@lang, "Close") %>
          <% else %>
            <%= t(@lang, "Join private room") %>
          <% end %>
        </button>
      </div>
    </form>
    <%= if @show_room_code_buttons do %>
      <.live_component module={RiichiAdvancedWeb.RoomCodeComponent} id="room-code" lang={@lang} ruleset={@ruleset} set_room_code={&send(self(), {:set_room_code, &1})} />
    <% end %>
    <div class="index-version"><a href="https://github.com/EpicOrange/riichi_advanced/blob/main/CHANGELOG.md"><%= @version %></a></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#index-page") |> JS.show(to: "#about-page")}><%= t(@lang, "About") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced" target="_blank"><%= t(@lang, "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP" target="_blank"><%= t(@lang, "Discord") %></a></button>
      <button phx-click="goto_scoringtest"><%= t(@lang, "Scorer") %></button>
      <button phx-click={JS.hide(to: "#index-page") |> JS.show(to: "#log-menu-page")}><%= t(@lang, "Logs") %></button>
    </div>
    """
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

  attr :client_settings, :any, required: true
  attr :lang, :any, required: true
  attr :version, :any, required: true
  def about_page(assigns) do
    ~H"""
    <div class="title">
      <div class="title-riichi">Riichi</div>
      <div class="title-advanced">Advanced</div>
      <div class="tile 8m"></div>
      <div class="tile 7z"></div>
    </div>
    <form>
      <%= t(@lang, "Created by Dani in their spare time.") %>
      <%= t(@lang, "For more information, drop a message in our Discord!") %>
      <hr/>
      <%= t(@lang, "Special thanks to our beta testers:") %>
      <ul class="beta-testers">
        <li :for={user <- Enum.shuffle(beta_testers())}><%= user %></li>
      </ul>
    </form>
    <div class="index-version"><%= @version %></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#about-page") |> JS.show(to: "#index-page")}><%= t(@lang, "Back") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced"><%= t(@lang, "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP"><%= t(@lang, "Discord") %></a></button>
      <button phx-click="goto_scoringtest"><%= t(@lang, "Scorer") %></button>
      <button phx-click={JS.hide(to: "#about-page") |> JS.show(to: "#log-menu-page")}><%= t(@lang, "Logs") %></button>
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
      <input type="text" name="log_id" placeholder={t(@lang, "Log ID:")} value={@log_id}/>
      <br/>
      <%= if @error_message != nil do %>
        <div class="form-error"><%= @error_message %></div>
      <% end %>
      <button type="submit" class="enter-button"><%= t(@lang, "View log") %></button>
    </form>
    <div class="index-version"><%= @version %></div>
    <div class="index-bottom-buttons">
      <button phx-click={JS.hide(to: "#log-menu-page") |> JS.show(to: "#about-page")}><%= t(@lang, "About") %></button>
      <button><a href="https://github.com/EpicOrange/riichi_advanced"><%= t(@lang, "Source") %></a></button>
      <button><a href="https://discord.gg/5QQHmZQavP"><%= t(@lang, "Discord") %></a></button>
       <button phx-click="goto_scoringtest"><%= t(@lang, "Scorer") %></button>
      <button phx-click={JS.hide(to: "#log-menu-page") |> JS.show(to: "#index-page")}><%= t(@lang, "Back") %></button>
    </div>
    """
  end
  
end