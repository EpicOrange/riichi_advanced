defmodule RiichiAdvancedWeb.RoomComponents do
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import RiichiAdvancedWeb.Translations

  @tips [
    "If the AI is stuck or missing, clicking the center compass will attempt to unstuck them.",
    "Clicking on the center compass will briefly show score differences relative to each opponent.",
    "After someone calls a win, hover over the winning hand to see how it breaks into sets. (On mobile: tap the winning hand.)",
    "Public rooms show up in the lobby screen. The lobby screen only exists if there is at least one public room, otherwise the Play button just drops you directly in a new room.",
    "To join a private room, press \"Join private room\" in the main menu and enter the room code of the room you want to join. Then hit Play.",
    "If you scroll down now, or during a game, you can see the JSON representation of the ruleset you're playing. Which you can modify and play in the Custom ruleset.",
    "You can double click or right click to discard your drawn tile or skip a call. (On mobile: double tap or long tap.)",
    "When you start a game, it will send a message saying \"Log ID:\" followed by a code. You can use this code at (main menu) > Logs to view a replay of this game afterwards.",
    "A game's log ID can also be found via the Copy Log button on the upper right.",
    "After a win, you can hover over (or tap) players and arrows in the point exchange screen to view a detailed breakdown of each point transferred.",
    "Click/tap the rules tabs on the left to view the current rules in play.",
    "When viewing the rules on the tabs on the left, you can hover/tap any tile to enlarge it.",
    "You may apply any custom modifications to the ruleset by typing them in the Config tab of Game Settings. See the documentation link in the Custom gamemode for more details.",
    "The AI players for most variants, including Riichi, simply discards towards their closest win condition.",
    "The AI players for some variants will try to call tiles every opportunity they get. These variants are Fuzhou, Vietnamese, Filipino, and Shenyang.",
    "The AI players for Minefield, American, and Chinitsu Challenge are specialized for those rulesets.",
    "Choosing a ruleset (in the Room Settings menu) simply applies a preset set of mods in the Mods tab.",
    "Riichi Advanced attempts to be mobile-friendly and tries to support all major browsers. This isn't easy, so if you find something amiss, join the Discord!",
    "Riichi Advanced is open-source, and is currently hosted on GitHub.",
    "If you want to play with every player showing their hands, enable the \"Open Hands\" mod in Room Settings.",
    "If the AI is too fast or too slow, try toggling the \"Change AI Speed\" mod in Room Settings.",
    "The endgame screen takes 30 seconds to advance. If you want it to take longer, toggle the \"Win Timer\" mod in Room Settings.",
    "With the Show Waits mod on, you can hover over any revealed tenpai hand to see all the tiles it's waiting on. (On mobile: tap the opponent's hand.)",
    "On the win screen, you can check which part of your hand contributes to each awarded yaku (win pattern) by hovering over the yaku name. (On mobile: tap the yaku name.)"

    # can also add tips about specific rulesets
    # e.g. "In Space Mahjong, any three different winds form a sequence."
    # will need a mechanism to only show them in the Space Mahjong lobby though
  ]
  def tips, do: @tips

  attr :lang, :any, required: true
  def tips_component(assigns) do
    assigns = assign(assigns, :tips, @tips)
    ~H"""
    <div id="tips-component" class="tips-component" phx-hook="TipsComponent">
      <%= pt(@lang, "Label of a game tip, will be followed by text of a game tip (e.g. Tip 1: tip text).", "Tip") %>
      <span></span>:
      <span class="hidden" :for={tip <- @tips}><%= dpt(@lang, "Text of a game tip.", tip) %></span>
    </div>
    """
  end


  attr :lang, :any, required: true
  attr :room_code_error, :any, required: true
  attr :show_room_code_buttons, :any, required: true
  def room_code_component(assigns) do
    ~H"""
    <div id="room-code-component" class={["room-code-modal", not @show_room_code_buttons && "hidden"]} phx-hook="RoomCodeComponent">
      <span id="room-code-display" class="room-code-display" phx-update="ignore">
        <%= pt(@lang, "Label for a room code entry menu, followed by the currently entered code.", "Enter room code:") %>
        <div class="tile 1x"></div>
        <div class="tile 1x"></div>
        <div class="tile 1x"></div>
      </span>
      <span class="room-code-error-display" :if={@room_code_error != nil}>
        <%= case @room_code_error do %>
        <%   :room_loading -> %><%= pt(@lang, "Loading text for entering a game room.", "Loading...") %>
        <%   :room_not_found -> %><%= pt(@lang, "Error message when entering a game room.", "Room not found!") %>
        <%   _ -> %>
        <% end %>
      </span>
      <br>
      <div id="room-code-buttons" class="room-code-buttons" phx-update="ignore">
        <button type="button" data-tile="1m"><div class="tile flat 1m"></div></button>
        <button type="button" data-tile="2m"><div class="tile flat 2m"></div></button>
        <button type="button" data-tile="3m"><div class="tile flat 3m"></div></button>
        <button type="button" data-tile="4m"><div class="tile flat 4m"></div></button>
        <button type="button" data-tile="5m"><div class="tile flat 5m"></div></button>
        <button type="button" data-tile="6m"><div class="tile flat 6m"></div></button>
        <button type="button" data-tile="7m"><div class="tile flat 7m"></div></button>
        <button type="button" data-tile="8m"><div class="tile flat 8m"></div></button>
        <button type="button" data-tile="9m"><div class="tile flat 9m"></div></button>
        <br/>
        <button type="button" data-tile="1p"><div class="tile flat 1p"></div></button>
        <button type="button" data-tile="2p"><div class="tile flat 2p"></div></button>
        <button type="button" data-tile="3p"><div class="tile flat 3p"></div></button>
        <button type="button" data-tile="4p"><div class="tile flat 4p"></div></button>
        <button type="button" data-tile="5p"><div class="tile flat 5p"></div></button>
        <button type="button" data-tile="6p"><div class="tile flat 6p"></div></button>
        <button type="button" data-tile="7p"><div class="tile flat 7p"></div></button>
        <button type="button" data-tile="8p"><div class="tile flat 8p"></div></button>
        <button type="button" data-tile="9p"><div class="tile flat 9p"></div></button>
        <br/>
        <button type="button" data-tile="1s"><div class="tile flat 1s"></div></button>
        <button type="button" data-tile="2s"><div class="tile flat 2s"></div></button>
        <button type="button" data-tile="3s"><div class="tile flat 3s"></div></button>
        <button type="button" data-tile="4s"><div class="tile flat 4s"></div></button>
        <button type="button" data-tile="5s"><div class="tile flat 5s"></div></button>
        <button type="button" data-tile="6s"><div class="tile flat 6s"></div></button>
        <button type="button" data-tile="7s"><div class="tile flat 7s"></div></button>
        <button type="button" data-tile="8s"><div class="tile flat 8s"></div></button>
        <button type="button" data-tile="9s"><div class="tile flat 9s"></div></button>
        <br/>
        <button type="button" data-tile="1z"><div class="tile flat 1z"></div></button>
        <button type="button" data-tile="2z"><div class="tile flat 2z"></div></button>
        <button type="button" data-tile="3z"><div class="tile flat 3z"></div></button>
        <button type="button" data-tile="4z"><div class="tile flat 4z"></div></button>
        <button type="button" data-tile="5z"><div class="tile flat 5z"></div></button>
        <button type="button" data-tile="6z"><div class="tile flat 6z"></div></button>
        <button type="button" data-tile="7z"><div class="tile flat 7z"></div></button>
        <button type="button"><div class="tile flat 2x"></div></button>
        <button type="button"><div class="tile flat 1t"></div></button>
      </div>
      <input type="hidden" id="room-code" name="room-code" phx-update="ignore"/>
    </div>
    """
  end

  # def handle_room_event("asdf", _assigns, socket) do
  #   {:halt, socket}
  # end

  def handle_room_event(_event, _assigns, socket), do: {:cont, socket}

end