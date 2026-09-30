defmodule RiichiAdvancedWeb.GameComponents do
  alias RiichiAdvanced.Constants
  alias RiichiAdvanced.GameState
  alias RiichiAdvanced.GameState.Marking
  alias RiichiAdvanced.GameState.Rules
  alias RiichiAdvanced.RoomState
  alias RiichiAdvanced.Utils
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import Phoenix.LiveView
  import RiichiAdvancedWeb.GameModalComponents
  import RiichiAdvancedWeb.Translations

  def on_mount(:default, assigns, _session, socket) do
    socket = socket
    |> attach_hook(__MODULE__, :handle_event, &handle_event/3)
    |> attach_hook(RiichiAdvancedWeb.GameModalComponents, :handle_event, &handle_modal_event/3)
    |> assign(:lang, Map.get(assigns, "lang", "en"))
    |> assign(:client_settings, %{})
    # for <.score_window>
    |> assign(:waiting_on_timer, false)
    |> assign(:arrow_hovered, nil)
    |> assign(:yaku_hover_info, %RiichiAdvancedWeb.GameModalComponents.YakuHoverInfo{})
    {:cont, socket}
  end

  attr :state, :any, required: true
  attr :ruleset, :any, required: true
  attr :seat, :any, required: true
  attr :game_state, :any, required: true
  attr :viewer, :any, required: true
  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :display_riichi_sticks, :any, required: true
  attr :display_honba, :any, required: true
  attr :waiting_on_timer, :any, required: true
  attr :arrow_hovered, :any, required: true
  attr :yaku_hover_info, :any, required: true
  attr :marking, :any, required: true
  attr :revealed_tiles, :any, required: true
  attr :loading, :any, required: true
  attr :messages, :any, required: true
  attr :messages_state, :any, required: true
  attr :interaction_state, :any, required: true
  attr :tutorial_state, :any, required: true
  slot :inner_block
  slot :log_control
  def game_view(assigns) do
    ~H"""
    <div id="container" class={[@ruleset == "minefield" && "minefield"]} phx-hook="ClickListener">
      <%= if Rules.has_key?(@state.rules_ref, "custom_style") do %>
        <.live_component module={RiichiAdvancedWeb.CustomStyleComponent} id="custom-tiles" style={Rules.get(@state.rules_ref, "custom_style", %{})}/>
      <% end %>
      <input id="mobile-zoom-checkbox" type="checkbox" class="mobile-zoom-checkbox" phx-update="ignore">
      <label for="mobile-zoom-checkbox">
        <svg xmlns="http://www.w3.org/2000/svg" width="100%" height="100%" stroke="#f4f0eb" fill="#f4f0eb" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5" d="M8 4H4m0 0v4m0-4 5 5m7-5h4m0 0v4m0-4-5 5M8 20H4m0 0v-4m0 4 5-5m7 5h4m0 0v-4m0 4-5-5"/>
        </svg>
        <svg xmlns="http://www.w3.org/2000/svg" width="100%" height="100%" stroke="#f4f0eb" fill="#f4f0eb" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5" d="M5 9h4m0 0V5m0 4L4 4m15 5h-4m0 0V5m0 4 5-5M5 15h4m0 0v4m0-4-5 5m15-5h-4m0 0v4m0-4 5 5"/>
        </svg>
      </label>
      <input id="tile-numbers-checkbox" type="checkbox" class="tile-numbers-checkbox" phx-update="ignore">
      <label for="tile-numbers-checkbox" class="game-bottom-element">123</label>
      <.live_component module={RiichiAdvancedWeb.HandComponent}
        id={"hand #{Utils.get_relative_seat(@seat, seat)}"}
        game_state={@game_state}
        revealed?={@viewer == seat or @state.players[seat].hand_revealed or @state.log_seeking_mode}
        your_hand?={@viewer == seat}
        your_turn?={@seat == @state.turn}
        awaiting_discard?={@state.awaiting_discard and player.last_discard == nil}
        seat={seat}
        viewer={@viewer}
        hand={player.hand}
        draw={player.draw}
        calls={player.calls}
        aside={player.aside}
        status={player.status}
        saki={if Map.has_key?(@state, :saki) do @state.saki else nil end}
        marking={@state.marking[@seat]}
        called_tile={@interaction_state.hovered_called_tile}
        call_choice={@interaction_state.hovered_call_choice}
        playable_indices={@interaction_state.playable_indices}
        selected_index={@interaction_state.selected_index}
        preplayed_index={@interaction_state.preplayed_index}
        dead_hand_buttons={Rules.get(@state.rules_ref, "dead_hand_buttons", false)}
        dead_hand?={"dead_hand" in @state.players[seat].status}
        play_tile={&send(self(), {:play_tile, &1, false})}
        force_play_tile={&send(self(), {:play_tile, &1, true})}
        mark_tile={&send(self(), {:mark_tile, seat, &1, &2})}
        unmark_tile={&send(self(), {:unmark_tile, seat, &1, &2})}
        hover={&send(self(), {:hover, &1})}
        hover_off={fn -> send(self(), :hover_off) end}
        reindex_hand={&send(self(), {:reindex_hand, &1, &2})}
        :for={{seat, player} <- @state.players} />
      <.live_component module={RiichiAdvancedWeb.PondComponent}
        id={"pond #{Utils.get_relative_seat(@seat, seat)}"}
        game_state={@game_state}
        seat_turn?={seat == @state.turn}
        viewer_buttons?={not Enum.empty?(@state.players[@seat].buttons)}
        seat={seat}
        viewer={@viewer}
        pond={player.pond}
        riichi={"riichi" in player.status}
        saki={if Map.has_key?(@state, :saki) do @state.saki else nil end}
        marking={@state.marking[@seat]}
        four_rows?={Rules.get(@state.rules_ref, "four_rows_discards", false)}
        :for={{seat, player} <- @state.players} />
      <.live_component module={RiichiAdvancedWeb.CornerInfoComponent}
        id={"corner-info #{Utils.get_relative_seat(@seat, seat)}"}
        game_state={@game_state}
        seat={seat}
        viewer={@viewer}
        player={player}
        kyoku={@state.kyoku}
        saki={if Map.has_key?(@state, :saki) do @state.saki else nil end}
        all_drafted={if Map.has_key?(@state, :saki) do RiichiAdvanced.GameState.Saki.check_if_all_drafted(@state) else nil end}
        num_players={length(@state.available_seats)}
        display_round_marker={Rules.get(@state.rules_ref, "display_round_marker", true)}
        always_east_round={Rules.get(@state.rules_ref, "always_east_round", false)}
        ai_thinking={@state.players[seat].ai_thinking}
        :for={{seat, player} <- @state.players} />
      <.live_component module={RiichiAdvancedWeb.BigTextComponent}
        id={"big-text #{Utils.get_relative_seat(@seat, seat)}"}
        game_state={@game_state}
        seat={seat}
        relative_seat={Utils.get_relative_seat(@seat, seat)}
        lang={@lang}
        big_text={player.big_text}
        :if={player.big_text != ""}
        :for={{seat, player} <- @state.players} />
      <.live_component module={RiichiAdvancedWeb.CompassComponent}
        id="compass"
        game_state={@game_state}
        seat={@seat}
        viewer={@viewer}
        turn={@state.turn}
        tiles_left={length(@state.wall) - @state.wall_index}
        kyoku={@state.kyoku}
        honba={@state.honba}
        riichi_sticks={Utils.try_integer(@state.pot / max(1, Rules.get(@state.rules_ref, "score_calculation", %{}) |> Map.get("riichi_value", 1)))}
        riichi={Map.new(@state.players, fn {seat, player} -> {seat, player.riichi_stick} end)}
        score={Map.new(@state.players, fn {seat, player} -> {seat, player.score} end)}
        display_riichi_sticks={@display_riichi_sticks}
        display_honba={@display_honba}
        score_e_notation={Rules.get(@state.rules_ref, "score_e_notation", false)}
        available_seats={@state.available_seats}
        is_bot={Map.new([:east, :south, :west, :north], fn seat -> {seat, is_pid(Map.get(@state, seat))} end)} />
      <%= if @state.visible_screen != nil do %>
        <.win_window
          lang={@lang}
          client_settings={@client_settings}
          timer={@state.timer}
          waiting_on_timer={@waiting_on_timer}
          visible_screen={@state.visible_screen}
          winner={Map.get(@state.winners, Enum.at(@state.winner_seats, @state.winner_index), nil)}
          yaku_hover_info={@yaku_hover_info} />
        <.score_window
          lang={@lang}
          client_settings={@client_settings}
          seat={@seat}
          players={@state.players}
          winners={@state.winners}
          delta_scores={@state.delta_scores}
          delta_scores_reason={@state.delta_scores_reason}
          timer={@state.timer}
          arrow_hovered={@arrow_hovered}
          waiting_on_timer={@waiting_on_timer}
          visible_screen={@state.visible_screen}
          available_seats={@state.available_seats}
          txns={@state.txns}
          kyoku={@state.kyoku}
          next_dealer={@state.next_dealer}
          rules_ref={@state.rules_ref} />
        <.end_window
          lang={@lang}
          client_settings={@client_settings}
          players={@state.players}
          visible_screen={@state.visible_screen} />
      <% end %>
      <.error_window lang={@lang} error={@state.error} client_settings={@client_settings} :if={@state.error != nil}/>
      <%= if @viewer != :spectator do %>
        <div class="buttons" :if={not @interaction_state.hide_buttons and @state.players[@seat].declared_yaku != []}>
          <%= if @marking and not Enum.empty?(@state.marking[@seat]) do %>
            <button phx-cancellable-click="confirm_marked_objects" :if={Keyword.has_key?(@state.marking[@seat], :needs_confirm)}><%= t(@lang, "Confirm") %></button>
            <button phx-cancellable-click="clear_marked_objects" :if={Marking.num_objects_needed(@state.marking[@seat]) > 1}><%= t(@lang, "Clear") %></button>
            <button phx-cancellable-click="cancel_marked_objects" :if={Keyword.get(@state.marking[@seat], :cancellable)}><%= t(@lang, "Cancel") %></button>
          <% else %>
            <%= if not Enum.empty?(@state.players[@seat].call_buttons) do %>
              <%= if Enum.all?(@state.players[@seat].call_buttons, fn {called_tile, _choices} -> called_tile != "saki" end) do %>
                <button phx-cancellable-click="cancel_call_buttons"><%= t(@lang, "Cancel") %></button>
              <% end %>
            <% else %>
              <%= for button <- @state.players[@seat].buttons, button_display_name <- [dt(@lang, get_button_name(@state.rules_ref, button))] do %>
                <button class={[String.length(button_display_name) >= 40 && "small-text"]} phx-cancellable-click="button_clicked" phx-hover="hover_button" phx-hover-off="hover_off_button" phx-value-name={button}><%= button_display_name %></button>
              <% end %>
            <% end %>
          <% end %>
        </div>
        <.live_component module={RiichiAdvancedWeb.HandPianoComponent}
          id="hand-piano-component"
          hand={@state.players[@seat].hand ++ @state.players[@seat].draw}
          num_hand_keys={length(@state.players[@seat].hand)}
          num_draw_keys={length(@state.players[@seat].draw)}
          game_state={@game_state}
          seat={@seat}
          viewer={@viewer}
          marking={@state.marking[@seat]}
          your_turn?={@seat == @state.turn}
          playable_indices={@interaction_state.playable_indices}
          play_tile={&send(self(), {:play_tile, &1, false})}
          mark_tile={&send(self(), {:mark_tile, @seat, &1, &2})}
          unmark_tile={&send(self(), {:unmark_tile, @seat, &1, &2})}
          hover={&send(self(), {:hover, &1})}
          hover_off={fn -> send(self(), :hover_off) end}
          selected_index={@interaction_state.selected_index} />
        <div class="call-buttons-container">
          <%= for {called_tile, choices} <- @state.players[@seat].call_buttons do %>
            <%= if not Enum.empty?(choices) do %>
              <div class="call-buttons">
                <%= if called_tile != "saki" do %>
                  <%= if called_tile != nil do %>
                    <div class={["tile", Utils.strip_attrs(called_tile)]}></div>
                    <div class="call-button-separator"></div>
                  <% end %>
                  <%= for choice <- choices do %>
                    <button class="call-button" phx-cancellable-click="call_button_clicked" phx-value-tile={Utils.strip_attrs(called_tile)} phx-value-choice={Enum.join(Utils.strip_attrs(choice), ",")}>
                    <%= for tile <- choice do %>
                      <div class={["tile", Utils.strip_attrs(tile)]}></div>
                    <% end %>
                    </button>
                  <% end %>
                <% else %>
                  <%= for choice <- choices do %>
                    <button class="call-button" phx-cancellable-click="saki_card_clicked" phx-value-choice={choice}>
                    <%= for card <- choice do %>
                      <div class={["saki-card", @state.saki.version, card]}></div>
                    <% end %>
                    </button>
                  <% end %>
                <% end %>
              </div>
            <% end %>
          <% end %>
        </div>
      <% end %>
      <.live_component module={RiichiAdvancedWeb.RevealedTilesComponent}
        id="revealed-tiles"
        game_state={@game_state}
        viewer={@viewer}
        revealed_tiles={@revealed_tiles}
        max_revealed_tiles={@state.max_revealed_tiles}
        marking={@state.marking[@seat]} />
      <.live_component module={RiichiAdvancedWeb.ScryedTilesComponent}
        id="scryed-tiles"
        game_state={@game_state}
        viewer={@viewer}
        wall={@state.wall}
        wall_index={@state.wall_index}
        num_scryed_tiles={@state.players[@seat].num_scryed_tiles}
        named_scryed_tiles={Enum.map(@state.named_scryed_tiles, &GameState.from_named_tile(@state, %{seat: @seat}, &1))}
        marking={@state.marking[@seat]}
        :if={@state.players[@seat].num_scryed_tiles > 0 or not Enum.empty?(@state.named_scryed_tiles)} />
      <.live_component module={RiichiAdvancedWeb.DeclareYakuComponent}
        id="declare-yaku"
        game_state={@game_state}
        viewer={@viewer}
        yakus={Rules.get(@state.rules_ref, "declarable_yaku", [])}
        :if={@state.players[@seat].declared_yaku == []} />
      <div class="display-wall-hover game-bottom-element" :if={Rules.get(@state.rules_ref, "display_wall", false)} phx-click="noop"><%= t(@lang, "Show wall") %></div>
      <.live_component module={RiichiAdvancedWeb.DisplayWallComponent}
        id="display-wall"
        game_state={@game_state}
        viewer={@viewer}
        seat={@seat}
        kyoku={@state.kyoku}
        wall={@state.wall}
        dead_wall={@state.dead_wall}
        atop_wall={@state.atop_wall}
        wall_length={length(Rules.get(@state.rules_ref, "wall", []))}
        dice={@state.dice}
        dice_roll={Enum.sum(@state.dice)}
        wall_index={@state.wall_index}
        dead_wall_index={@state.dead_wall_index}
        revealed_tiles={@state.revealed_tiles}
        reserved_tiles={@state.reserved_tiles}
        drawn_reserved_tiles={@state.drawn_reserved_tiles}
        available_seats={@state.available_seats}
        :if={Rules.get(@state.rules_ref, "display_wall", false)} />
      <div class="big-text" :if={@loading}><%= t(@lang, "Loading...") %></div>
      <div class="auto-buttons game-bottom-element">
        <%= for {{name, desc, checked, _}, i} <- Enum.with_index(@state.players[@seat].auto_buttons) do %>
          <input id={"auto-button-" <> name} type="checkbox" class="auto-button" phx-click="auto_button_toggled" phx-value-name={name} phx-value-enabled={if checked do "true" else "false" end} checked={checked}>
          <label for={"auto-button-" <> name} title={desc} data-name={t(@lang, get_auto_button_name(@state.rules_ref, name))} tabindex={i}><%= Rules.get(@state.rules_ref, "auto_buttons", %{})[name]["display_name"] %></label>
        <% end %>
      </div>
      <div class="display-am-hand-hover game-bottom-element" phx-hover="hover_hand" phx-hover-off="hover_off_hand" phx-value-seat={@seat} :if={Rules.get(@state.rules_ref, "show_nearest_american_hand", false)}></div>
      <div class="display-am-hand-container" :if={Rules.get(@state.rules_ref, "show_nearest_american_hand", false) and @interaction_state.hovered_hand != nil}>
        <%= for %{am_match_definition: am_match_definition, arranged_hand: arranged_hand, difficulty: difficulty, yaku: yaku} <- @state.players[@interaction_state.hovered_hand].cache.closest_american_hands do %>
          <div class="display-am-hand" :if={arranged_hand}>
            <%= for tile <- arranged_hand do %>
              <div class={Utils.get_tile_class(tile)}></div>
            <% end %>
            <div class="display-am-hand-info">
              <%= dt(@lang, yaku.display_name) %>
              (<%= yaku.value %> <span class="display-am-hand-type"><%= if yaku.concealed do %>c<% else %>x<% end %></span>)
            </div>
            <div class="display-am-hand-difficulty" :if={RiichiAdvanced.GameState.Debug.debug_am_difficulty() or Rules.get(@state.rules_ref, "debug_am_difficulty", false)}>
              (difficulty <%= difficulty %>)
            </div>
          </div>
        <% end %>
      </div>
      {render_slot(@log_control)}
      <div class={["big-text"]} :if={@loading}><%= t(@lang, "Loading...") %></div>
      <%= if RiichiAdvanced.GameState.Debug.debug_status() or Rules.get(@state.rules_ref, "debug_status", false) do %>
        <div class={["status-line", Utils.get_relative_seat(@seat, seat)]} :for={{seat, player} <- @state.players}>
          <div class="status-text" :for={status <- player.status}><%= status %></div>
          <div class="status-text" :for={{name, value} <- player.counters}><%= "#{name}: #{value}" %></div>
          <div class="status-text" :for={button_name <- player.buttons}><%= "[#{button_name}]" %></div>
          <div class="status-text" :if={not Enum.empty?(player.call_buttons)}><%= "{#{get_in(player.choice.name)}}" %></div>
          <div class="status-text" :if={@state.marking[@seat] != []}>
            <%= [marked, needed] = Marking.num_marks_needed?(@state.marking[@seat]) %>
            <%= cond do %>
            <%    Marking.confirmed?(@state.marking[@seat], false) -> %><%= "<marking #{marked}/#{needed} confirmed>" %>
            <%    true -> %><%= "<marking #{marked}/#{needed}>" %>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class={["status-line", Utils.get_relative_seat(@seat, seat)]} :for={{seat, player} <- @state.players}>
          <%= for status <- player.status, status in Rules.get(@state.rules_ref, "shown_statuses_public", []) or (seat == @viewer and status in Rules.get(@state.rules_ref, "shown_statuses", [])) do %>
            <div class="status-text"><%= status %></div>
          <% end %>
          <%= for {name, value} <- player.counters, name in Rules.get(@state.rules_ref, "shown_statuses_public", []) or (seat == @viewer and name in Rules.get(@state.rules_ref, "shown_statuses", [])) do %>
            <div class="status-text"><%= "#{name}: #{value}" %></div>
          <% end %>
        </div>
      <% end %>
      <%= if Rules.has_key?(@state.rules_ref, "show_waits") do %>
        <% waits = if @interaction_state.hovered_hand != nil and @interaction_state.hovered_hand != @seat and is_map(@interaction_state.visible_opponent_waits) do
             Map.get(@interaction_state.visible_opponent_waits, @interaction_state.hovered_hand, :loading)
           else
             if @interaction_state.show_waits_index != nil and is_map(@interaction_state.visible_waits) do
               Map.get(@interaction_state.visible_waits, @interaction_state.show_waits_index, :loading)
             else [] end
           end %>
        <%= if waits == :loading do %>
          <div class="visible-waits-container">
            <div class="visible-waits visible-waits-loading">
              <%= t(@lang, "Calculating waits...") %>
            </div>
          </div>
        <% else %>
          <div class="visible-waits-container" :if={not Enum.empty?(waits)}>
            <% has_label = Enum.any?(waits, fn {_wait, _num, label} -> label != nil end) %>
            <div class={["visible-waits"] ++ if has_label do ["spaced"] else [] end}>
              <%= for {wait, num, label} <- waits do %>
                <div class="visible-wait">
                  <div class="visible-wait-num"><%= num %></div>
                  <div class="visible-wait-label" :if={label != nil}><%= label %></div>
                  <div class={Utils.get_tile_class(wait, 0, %{}, if num == 0 do ["inactive"] else [] end)}><%= Phoenix.HTML.raw RiichiAdvancedWeb.HandComponent.debug_tile(wait) %></div>
                </div>
              <% end %>
              &nbsp;=&nbsp;<%= waits |> Enum.map(fn {_wait, num, _label} -> num end) |> Enum.sum() %>
            </div>
          </div>
        <% end %>
      <% end %>
      <div class="tutorial-overlay" :if={@tutorial_state != nil}>
        <.live_component module={RiichiAdvancedWeb.TutorialOverlayComponent}
          id="tutorial-overlay"
          game_state={@game_state}
          ruleset={@ruleset}
          lang={@lang}
          waiting_for_click={@tutorial_state.waiting_for_click}
          play_scene={&send(self(), {:play_scene, &1})}
          await_click={&send(self(), {:await_click, &1})}
          force_event={&send(self(), {:force_event, &1, &2, &3})} />
      </div>
      <div class="top-right-container">
        <.live_component module={RiichiAdvancedWeb.CenterpieceStatusBarComponent}
          id="centerpiece-status-bar"
          tiles_left={length(@state.wall) - @state.wall_index}
          honba={@state.honba}
          riichi_sticks={Utils.try_integer(@state.pot / max(1, Rules.get(@state.rules_ref, "score_calculation", %{}) |> Map.get("riichi_value", 1)))}
          display_riichi_sticks={@display_riichi_sticks}
          display_honba={@display_honba} />
        <.menu_buttons lang={@lang} back_button={true} log_button={true} client_settings={@client_settings}/>
      </div>
      <.live_component module={RiichiAdvancedWeb.RulesPopoverComponent} id="rules-popover" rules_text={@state.rules_text} rules_text_order={@state.rules_text_order} lang={@lang} />
      <.live_component module={RiichiAdvancedWeb.MessagesComponent} id="messages" messages={@messages} messages_state={@messages_state} lang={@lang} />
      <div class="ruleset">
        <div class="ruleset-text"><%= t(@lang, "Ruleset:") %></div>
        <textarea readonly><%= Rules.get(@state.rules_ref, :ruleset_json) %></textarea>
      </div>
    </div>
    """
  end

  defp get_button_name(_rules_ref, "skip"), do: "Skip"
  defp get_button_name(rules_ref, name) do
    buttons = Rules.get(rules_ref, "buttons", %{})
    get_in(buttons[name]["display_name"]) || "Button"
  end
  defp get_auto_button_name(rules_ref, name) do
    auto_buttons = Rules.get(rules_ref, "auto_buttons", %{})
    get_in(auto_buttons[name]["display_name"]) || ""
  end










  attr :lang, :string, required: true
  attr :ruleset, :any, required: true
  attr :mods, :any, required: true
  attr :categories, :any, required: true
  def mod_selection(assigns) do
    ~H"""
    <div class={["mods", "mods-#{@ruleset}"]}>
      <div class="mods-inner-container">
        <%= for {category, mods} <- Enum.group_by(@mods, fn {_name, mod} -> mod.category end) |> Enum.sort_by(fn {category, _mods} -> Enum.find_index(@categories, & &1 == category) end) do %>
          <div class="mod-category" :if={category}>
            <%= dt(@lang, category) %>
            <button class="mod-menu-button" phx-cancellable-click="toggle_category" phx-value-category={category}><%= t(@lang, "Toggle all") %></button>
          </div>
          <%= for {mod_id, mod} <- Enum.sort_by(mods, fn {_mod_name, mod} -> mod.index end) do %>
            <input id={mod_id} type="checkbox" phx-click="toggle_mod" phx-value-mod={mod_id} phx-value-enabled={if @mods[mod_id].enabled do "true" else "false" end} checked={@mods[mod_id].enabled}>
            <label for={mod_id} title={dt(@lang, mod.desc)} data-name={dt(@lang, mod.name)} tabindex={mod.index} class={["mod", mod.class]}>
              <%= dt(@lang, mod.name) %>
              <%= if mod.enabled and Enum.any?(mod.config, fn {_, config} -> length(config["values"]) >= 2 end) do %>
                |
                <%= for {config_name, config} <- mod.config do %>
                  <% num_values = length(config["values"]) %>
                  <%= case config["type"] do %>
                    <% _ when num_values == 0 -> %>
                      <input type="hidden" name={config_name}>
                    <% _ when num_values == 1 -> %>
                      <input type="hidden" name={config_name} value={Enum.at(config["values"], 0)}>
                    <% "dropdown" -> %>
                      <span class="mod-config-name"><%= dt(@lang, String.replace_prefix(config_name, "_", "")) %>:</span>
                      <form class="mod-config-dropdown" phx-change="change_mod_config" phx-value-mod={mod_id} phx-value-name={config_name}>
                        <select name={config_name}>
                          <%= for {value, i} <- Enum.with_index(config["values"]) do %>
                            <%= if value == config.value do %>
                              <option value={i} selected><%= dt(@lang, to_string(value)) %></option>
                            <% else %>
                              <option value={i}><%= dt(@lang, to_string(value)) %></option>
                            <% end %>
                          <% end %>
                        </select>
                      </form>
                    <% "slider" -> %>
                      <span class="mod-config-name"><%= dt(@lang, String.replace_prefix(config_name, "_", "")) %>:</span>
                      <form class="mod-config-slider" phx-change="change_mod_config" phx-value-mod={mod_id} phx-value-name={config_name}>
                        <input type="range" name={config_name} list={"#{mod_id}-#{config_name}-list"} min="0" max={length(config["values"])-1}>
                        <datalist id={"#{mod_id}-#{config_name}-list"}>
                          <option value={i} :for={{value, i} <- Enum.with_index(config["values"])}><%= value %></option>
                        </datalist>
                      </form>
                    <% _ -> %>
                  <% end %>
                <% end %>
              <% end %>
            </label>
          <% end %>
          <div class="mod-category-spacer"></div>
        <% end %>
        <div class="mods-bottom-buttons">
          <button class="mod-menu-button" id="save-mods-button" phx-hook="SaveModsButton" data-ruleset={@ruleset} data-saving-text={t(@lang, "Saving mods in browser...")} data-saved-text={t(@lang, "Saved mods in browser!")}><%= t(@lang, "Save mods in browser") %></button>
          <button class="mod-menu-button" id="load-mods-button" phx-hook="LoadModsButton" data-ruleset={@ruleset} data-loading-text={t(@lang, "Loading mods from browser...")} data-loaded-text={t(@lang, "Loaded mods from browser!")}><%= t(@lang, "Load mods from browser") %></button>
          <br/>
          <button class="mod-menu-button" id="export-mods-button" phx-hook="ExportModsButton" data-ruleset={@ruleset} data-saving-text={t(@lang, "Exporting mods to clipboard...")} data-saved-text={t(@lang, "Exported mods to clipboard!")}><%= t(@lang, "Export mods to clipboard") %></button>
          <button class="mod-menu-button" id="import-mods-button" phx-hook="ImportModsButton" data-ruleset={@ruleset} data-loading-text={t(@lang, "Importing mods from clipboard...")} data-loaded-text={t(@lang, "Imported mods from clipboard!")}><%= t(@lang, "Import mods from clipboard") %></button>
          <br/>
          <button class="mod-menu-button" phx-cancellable-click="reset_mods_to_default"><%= t(@lang, "Reset mods to default") %></button>
          <button class="mod-menu-button" phx-cancellable-click="randomize_mods"><%= t(@lang, "Randomize mods") %></button>
        </div>
      </div>
    </div>
    """
  end










  attr :back_button, :any, default: false
  attr :log_button, :boolean, default: false
  attr :client_settings, :map, default: %{}
  attr :lang, :string, required: true
  def menu_buttons(assigns) do
    ~H"""
    <div class="menu-buttons">
      <.live_component module={RiichiAdvancedWeb.CustomStyleComponent} id="custom-style" style={@client_settings}/>
      <input id="show-client-settings-checkbox" type="checkbox" class="show-client-settings-checkbox" phx-update="ignore">
      <label for="show-client-settings-checkbox" class="button">
        <svg xmlns="http://www.w3.org/2000/svg" width="100%" height="100%" fill="none" viewBox="0 0 24 24">
          <path stroke="black" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 13v-2a1 1 0 0 0-1-1h-.757l-.707-1.707.535-.536a1 1 0 0 0 0-1.414l-1.414-1.414a1 1 0 0 0-1.414 0l-.536.535L14 4.757V4a1 1 0 0 0-1-1h-2a1 1 0 0 0-1 1v.757l-1.707.707-.536-.535a1 1 0 0 0-1.414 0L4.929 6.343a1 1 0 0 0 0 1.414l.536.536L4.757 10H4a1 1 0 0 0-1 1v2a1 1 0 0 0 1 1h.757l.707 1.707-.535.536a1 1 0 0 0 0 1.414l1.414 1.414a1 1 0 0 0 1.414 0l.536-.535 1.707.707V20a1 1 0 0 0 1 1h2a1 1 0 0 0 1-1v-.757l1.707-.708.536.536a1 1 0 0 0 1.414 0l1.414-1.414a1 1 0 0 0 0-1.414l-.535-.536.707-1.707H20a1 1 0 0 0 1-1Z"/>
          <path stroke="black" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z"/>
        </svg>
      </label>
      <div class="client-settings-container" id="client-settings" phx-hook="RAClientSettings">
        <form class="client-settings" phx-change="change_client_settings">
          <%= t(@lang, "Color") %>:
          <select name="tile_back">
            <%= for {name, color, _color2} <- Constants.tile_colors() do %>
              <%= if color == Map.get(@client_settings, "tile_back_color") do %>
                <option value={color} selected><%= dt(@lang, name) %></option>
              <% else %>
                <option value={color}><%= dt(@lang, name) %></option>
              <% end %>
            <% end %>
          </select>
          <br>
          <%= t(@lang, "Table") %>:
          <select name="tablecloth">
            <%= for {name, color, _} <- Constants.tablecloth_colors() do %>
              <%= if color == Map.get(@client_settings, "tablecloth_color") do %>
                <option value={color} selected><%= dt(@lang, name) %></option>
              <% else %>
                <option value={color}><%= dt(@lang, name) %></option>
              <% end %>
            <% end %>
          </select>
          <select name="tablecloth_2">
            <%= for {name, _, color} <- Constants.tablecloth_colors() do %>
              <%= if color == Map.get(@client_settings, "tablecloth_color_2") do %>
                <option value={color} selected><%= dt(@lang, name) %></option>
              <% else %>
                <option value={color}><%= dt(@lang, name) %></option>
              <% end %>
            <% end %>
          </select>
          <br>
        </form>
      </div>
      <input type="checkbox" class="toggle-client-settings-button">
      <button class="language-dropdown-container">
        <form class="language-dropdown" phx-change="change_language">
          <select id="language-dropdown" name="lang">
            <%= for {name, code} <- Constants.langs() do %>
              <%= if code == @lang do %>
                <option value={code} selected><%= name %></option>
              <% else %>
                <option value={code}><%= name %></option>
              <% end %>
            <% end %>
          </select>
        </form>
        <div>
          <svg xmlns="http://www.w3.org/2000/svg" width="100%" height="100%" stroke="#000000" fill="#f4f0eb" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="m13 19 3.5-9 3.5 9m-6.125-2h5.25M3 7h7m0 0h2m-2 0c0 1.63-.793 3.926-2.239 5.655M7.5 6.818V5m.261 7.655C6.79 13.82 5.521 14.725 4 15m3.761-2.345L5 10m2.761 2.655L10.2 15"/>
          </svg>
        </div>
      </button>
      <%= if @back_button do %>
        <%= if is_binary(@back_button) do %>
          <label for={@back_button} class={["button", @back_button]}><%= t(@lang, "Back") %></label>
        <% else %>
          <button class="back" phx-cancellable-click="back"><%= t(@lang, "Back") %></button>
        <% end %>
      <% end %>
      <%= if @log_button do %>
        <button class="log" phx-cancellable-click="log"><%= t(@lang, "Copy log") %></button>
      <% end %>
    </div>
    """
  end

  defp handle_event("toggle_mod", %{"mod" => mod, "enabled" => enabled}, socket) do
    enabled = enabled == "true"
    if is_pid(socket.assigns.room_state) do
      GenServer.cast(socket.assigns.room_state, {:toggle_mod, mod, not enabled})
      {:halt, socket}
    else
      room_state = socket.assigns.room_state
      |> RoomState.toggle_mod(mod, not enabled)
      |> RoomState.start_update_rules_task()
      socket = assign(socket, :room_state, room_state)
      {:halt, socket}
    end
  end

  defp handle_event("change_mod_config", assigns, socket) do
    %{"mod" => mod, "name" => name} = assigns
    ix = String.to_integer(assigns[name])
    if is_pid(socket.assigns.room_state) do
      GenServer.cast(socket.assigns.room_state, {:change_mod_config, mod, name, ix})
      {:halt, socket}
    else
      room_state = socket.assigns.room_state
      |> RoomState.change_mod_config(mod, name, ix)
      |> RoomState.start_update_rules_task()
      socket = assign(socket, :room_state, room_state)
      {:halt, socket}
    end
  end

  defp handle_event("toggle_category", %{"category" => category}, socket) do
    if is_pid(socket.assigns.room_state) do
      GenServer.cast(socket.assigns.room_state, {:toggle_category, category})
      {:halt, socket}
    else
      room_state = socket.assigns.room_state
      |> RoomState.toggle_category(category)
      |> RoomState.start_update_rules_task()
      socket = assign(socket, :room_state, room_state)
      {:halt, socket}
    end
  end

  defp handle_event("reset_mods_to_default", _assigns, socket) do # 
    if is_pid(socket.assigns.room_state) do
      GenServer.cast(socket.assigns.room_state, :reset_mods_to_default)
      {:halt, socket}
    else
      room_state = socket.assigns.room_state
      |> RoomState.reset_mods_to_default()
      |> RoomState.start_update_rules_task()
      socket = assign(socket, :room_state, room_state)
      {:halt, socket}
    end
  end

  defp handle_event("randomize_mods", _assigns, socket) do
    if is_pid(socket.assigns.room_state) do
      GenServer.cast(socket.assigns.room_state, :randomize_mods)
      {:halt, socket}
    else
      room_state = socket.assigns.room_state
      |> RoomState.randomize_mods()
      |> RoomState.start_update_rules_task()
      socket = assign(socket, :room_state, room_state)
      {:halt, socket}
    end
  end

  defp handle_event("save_mods", _assigns, socket) do
    mods = if is_pid(socket.assigns.room_state) do
      GenServer.call(socket.assigns.room_state, :export_mods)
    else
      RoomState.get_enabled_mods(socket.assigns.room_state)
    end
    {:halt, %{key: "manual", ruleset: socket.assigns.ruleset, mods: mods}, socket}
  end

  defp handle_event("import_mods", %{"mods" => mods_json}, socket) do
    # silent 200kB limit
    if mods_json != nil and byte_size(mods_json) <= 200 * 1024 do
      case Jason.decode(mods_json) do
        {:ok, mods} ->
          if is_pid(socket.assigns.room_state) do
            GenServer.cast(socket.assigns.room_state, {:import_mods, mods})
            {:halt, socket}
          else
            room_state = socket.assigns.room_state
            |> RoomState.import_mods(mods)
            |> RoomState.start_update_rules_task()
            socket = assign(socket, :room_state, room_state)
            {:halt, socket}
          end
        _ -> {:halt, socket}
      end
    else {:halt, socket} end
  end

  ###

  defp handle_event("change_client_settings", assigns, socket) do
    socket = if not Map.has_key?(assigns, :client_settings) do
      assign(socket, :client_settings, %{
        "tile_back_color" => "#f0974c",
        "tablecloth_color" => "#0f6f2f",
        "tablecloth_color_2" => "#609060",
      })
    else socket end
    client_settings = socket.assigns.client_settings
    |> Map.put("tile_back_color", Map.get(assigns, "tile_back", Map.get(socket.assigns.client_settings, "tile_back_color", "#f0974c")))
    |> Map.put("tablecloth_color", Map.get(assigns, "tablecloth", Map.get(socket.assigns.client_settings, "tablecloth_color", "#0f6f2f")))
    |> Map.put("tablecloth_color_2", Map.get(assigns, "tablecloth_2", Map.get(socket.assigns.client_settings, "tablecloth_color_2", "#609060")))
    socket = assign(socket, :client_settings, client_settings)
    socket = push_event(socket, "save-client-settings", socket.assigns.client_settings)
    {:halt, socket}
  end
  defp handle_event("load_client_settings", assigns, socket) do
    try do
      client_settings = Jason.decode!(assigns)
      socket = assign(socket, :client_settings, client_settings)
      {:halt, socket}
    rescue
      _e -> {:halt, socket}
    end
  end
  defp handle_event("change_language", %{"lang" => lang}, socket), do: {:halt, assign(socket, :lang, lang)}
  defp handle_event(_event, _assigns, socket), do: {:cont, socket}

end