defmodule RiichiAdvancedWeb.GameModalComponents do
  alias RiichiAdvanced.GameState.Payment
  alias RiichiAdvanced.Riichi
  alias RiichiAdvanced.Utils
  use Phoenix.Component
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import RiichiAdvancedWeb.Translations

  attr :lang, :any, required: true
  attr :client_settings, :any, required: true
  attr :seat, :any, required: true
  attr :players, :any, required: true
  attr :winners, :any, required: true
  attr :delta_scores, :any, required: true
  attr :delta_scores_reason, :any, required: true
  attr :timer, :any, required: true
  attr :arrow_hovered, :any, required: true
  attr :waiting_on_timer, :any, required: true
  attr :visible_screen, :any, required: true
  attr :available_seats, :any, required: true
  attr :txns, :any, required: true
  attr :kyoku, :any, required: true
  attr :next_dealer, :any, required: true
  attr :rules_ref, :any, required: true
  def score_window(assigns) do
    ~H"""
    <div class={["game-modal-container", @visible_screen != :scores && "inactive"]}>
      <div class={["game-modal", "game-modal-hide"] ++ get_arrow_classes(@seat, @txns)}>
        <svg class="arrow t2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2u" style="--xpos: 6.875; --ypos: 3; --rotate: 90; --length: 7.5;"><use href="#arrow"/></svg>
        <svg class="arrow u2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2t" style="--xpos: 6.875; --ypos: 10.5; --rotate: -90; --length: 7.5;"><use href="#arrow"/></svg>
        <svg class="arrow k2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2s" style="--xpos: 4.5; --ypos: 6.625; --rotate: 0; --length: 5;"><use href="#arrow"/></svg>
        <svg class="arrow s2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2k" style="--xpos: 9.25; --ypos: 6.625; --rotate: 180; --length: 5;"><use href="#arrow"/></svg>
        <svg class="curve k2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2u" style="--xscale: 1; --yscale: 1; --xpos: 2.25; --ypos: 8;"><use href="#curve"/></svg>
        <svg class="curve s2u" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2u" style="--xscale: -1; --yscale: 1; --xpos: 8.75; --ypos: 8;"><use href="#curve"/></svg>
        <svg class="curve s2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="s2t" style="--xscale: -1; --yscale: -1; --xpos: 8.75; --ypos: 1.5;"><use href="#curve"/></svg>
        <svg class="curve k2t" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="k2t" style="--xscale: 1; --yscale: -1; --xpos: 2.25; --ypos: 1.5;"><use href="#curve"/></svg>
        <svg class="curve u2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2k" style="--xscale: 1; --yscale: 1; --xpos: 2.25; --ypos: 8;"><use href="#curve2"/></svg>
        <svg class="curve u2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="u2s" style="--xscale: -1; --yscale: 1; --xpos: 8.75; --ypos: 8;"><use href="#curve2"/></svg>
        <svg class="curve t2s" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2s" style="--xscale: -1; --yscale: -1; --xpos: 8.75; --ypos: 1.5;"><use href="#curve2"/></svg>
        <svg class="curve t2k" phx-hover="arrow_hover" phx-focus="arrow_hover" phx-hover-off="arrow_hover_off" phx-blur="arrow_hover_off" phx-value-key="t2k" style="--xscale: 1; --yscale: -1; --xpos: 2.25; --ypos: 1.5;"><use href="#curve2"/></svg>
        <%= if not Enum.empty?(@delta_scores) do %>
          <div class="delta-score-reason" style={"--width: #{String.length(@delta_scores_reason)}"} :if={@delta_scores_reason}><%= dt(@lang, @delta_scores_reason) %></div>
          <% placements = calculate_placements(@players, @delta_scores) %>
          <%= for dir <- [:self, :shimocha, :toimen, :kamicha] do %>
            <.live_component module={RiichiAdvancedWeb.ScoreBadgeComponent}
              id={"score-badge-#{dir}"}
              dir={dir}
              lang={@lang}
              seat={Utils.get_seat(@seat, dir)}
              placement={placements[Utils.get_seat(@seat, dir)]}
              name={@players[Utils.get_seat(@seat, dir)].nickname}
              score={@players[Utils.get_seat(@seat, dir)].score}
              delta_score={@delta_scores[Utils.get_seat(@seat, dir)]}
              :if={Utils.get_seat(@seat, dir) in @available_seats} />
          <% end %>
        <% end %>
        <div class={["score-ledger-container"] ++ [@arrow_hovered]} :if={@txns != nil and @players != nil}>
          <%= for {key, _total, line_items} <- format_txns(@txns, @seat, @players) do %>
            <table class={["score-ledger", key]}>
              <thead><tr>
                <th colspan="6"><%= key_title(@players, @seat, key) %>
                  <div class="score-ledger-mini">
                    <span class={["mini-self" | if mini_highlight?(key, :self) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :self) in @available_seats}></span>
                    <span class={["mini-shimocha" | if mini_highlight?(key, :shimocha) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :shimocha) in @available_seats}></span>
                    <span class={["mini-toimen" | if mini_highlight?(key, :toimen) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :toimen) in @available_seats}></span>
                    <span class={["mini-kamicha" | if mini_highlight?(key, :kamicha) do ["selected"] else [] end]} :if={Utils.get_seat(@seat, :kamicha) in @available_seats}></span>
                  </div>
                </th>
              </tr></thead>
              <tbody>
                <%= for %{op: op, prev: prev, amount: amount, result: result, reason: reason} <- line_items do %>
                  <tr class={if reason == "Total" do "score-ledger-total" else nil end}>
                    <td class=""><%= if is_number(prev) do prev else prev end %></td>
                    <td class="score-ledger-op"><%= display_op(op) %></td>
                    <td class="score-ledger-amount"><%= if amount != nil do Utils.try_integer(round(amount * 100) / 100) else "" end %></td>
                    <td><%= if op != nil do "=" else "" end %></td>
                    <td class="score-ledger-result"><%= if result != nil do Utils.try_integer(round(result * 100) / 100) else "" end %></td>
                    <td class="score-ledger-reason"><%= dt(@lang, reason) %></td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          <% end %>
        </div>
      </div>
      <div class="renchan-choice-container" :if={@seat == Riichi.get_east_player_seat(@kyoku, @available_seats) and "renchan_choice" in @players[@seat].status}>
        <input id="renchan-choice" type="checkbox" phx-click="toggle_next_dealer" checked={@renchan}>
        <label for="renchan-choice" class="renchan-choice">
          <%= if "renchan" in @players[@seat].status do %>
            <%= t(@lang, "Keeping dealership") %>
          <% else %>
            <%= if @is_last_round do %>
              <%= t(@lang, "Ending game") %>
            <% else %>
              <%= t(@lang, "Passing dealership") %>
            <% end %>
          <% end %>
        </label>
      </div>
      <div class="timer" phx-cancellable-click="ready_for_next_round">
        <%= cond do %>
          <% @timer == -1 -> %> <%= t(@lang, "Dismiss") %>
          <% @waiting_on_timer -> %> <%= t(@lang, "Waiting... ") %> (<%= @timer %>)
          <% true -> %> <%= t(@lang, "Skip") %> (<%= @timer %>)
        <% end %>
      </div>
      <svg>
        <symbol id="arrow">
          <defs>
            <linearGradient id="fade" x2="1">
              <stop offset="0%" stop-color="white" stop-opacity="0"/>
              <stop offset="100%" stop-color="white" stop-opacity="1"/>
            </linearGradient>
            <mask id="tailMask" maskContentUnits="userSpaceOnUse">
              <rect x="70" y="-50%" width="45" height="max(99999px, 100%)" fill="url(#fade)" stroke-width="0px"/>
              <rect x="115" y="-50%" width="max(99999px, 100%)" height="max(99999px, 100%)" fill="white" stroke-width="0px"/>
            </mask>
          </defs>
          <rect mask="url(#tailMask)" x="0" y="0" width="100%" height="50" style="transform:translate(-70px,calc(50% - 25px))"/>
          <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50" style="transform:translateX(calc(100% - 100px))"/>
        </symbol>
        <symbol id="curve" viewBox="0 0 125 200" overflow="visible">
          <defs>
            <linearGradient id="fade2" x1="0%" y1="100%" x2="100%" y2="100%">
              <stop offset="0%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="0"/>
            </linearGradient>
            <marker id="arrowhead2" viewBox="0 25 200 175" markerUnits="userSpaceOnUse" markerWidth="50" markerHeight="40" refX="90" refY="100" orient="0" fill="context-stroke">
              <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50 z" fill="white"/>
            </marker>
          </defs>
          <path d="M0,0 Q0,200 130,200" fill="none" stroke="url(#fade2)" stroke-width="12" marker-end="url(#arrowhead2)"/>
        </symbol>
        <symbol id="curve2" viewBox="0 0 125 200" overflow="visible">
          <defs>
            <linearGradient id="fade3" x1="0%" y1="100%" x2="0%" y2="0%">
              <stop offset="0%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="1"/>
              <stop offset="90%" stop-color="white" stop-opacity="0"/>
            </linearGradient>
            <marker id="arrowhead3" viewBox="0 25 200 175" markerUnits="userSpaceOnUse" markerWidth="50" markerHeight="40" refX="90" refY="100" orient="-90deg" fill="context-stroke">
              <path d="M 0,125 v 50 l 90,-75 -90,-75 v 50 z" fill="white"/>
            </marker>
          </defs>
          <path d="M150,200 Q0,200 0,0" fill="none" stroke="url(#fade3)" stroke-width="12" marker-end="url(#arrowhead3)"/>
        </symbol>
      </svg>
    </div>
    """
  end

  def get_name(seat, players) do
    cond do
      seat == nil -> "Pot"
      not Map.has_key?(players, seat) -> ""
      true ->
        ret = players[seat].nickname
        ret = if ret == "" or ret == nil do Atom.to_string(seat) |> String.capitalize() else ret end
        ret
    end
  end

  def format_txns(txns, seat, _players) do
    # first make ledger for arrows
    ret = for txn = %{from: from, to: to, line_items: line_items} <- txns, from != nil, reduce: [] do
      ret -> [{make_key(seat, from, to), Payment.get_txn_result(txn), Enum.reverse(line_items)} | ret]
    end
    # then make ledgers for individual players
    ret = for {seat2, txn} <- Payment.consolidate_txns(txns), reduce: ret do
      ret when seat2 == nil -> ret
      ret ->
        result = Payment.get_txn_result(txn)
        if result == 0 do
          ret
        else
          line_items = [%{op: nil, prev: nil, amount: nil, result: result, reason: "Total"} | txn.line_items]
          [{Utils.get_relative_seat(seat, seat2) |> Atom.to_string(), result, Enum.reverse(line_items)} | ret]
        end
    end
    
    ret
  end

  def get_arrow_classes(seat, txns) do
    Enum.flat_map(txns, fn %{from: from, to: to} -> case {from && Utils.get_relative_seat(seat, from), to && Utils.get_relative_seat(seat, to)} do
      {:shimocha, :shimocha} -> ["shimocha"]
      {:shimocha, :toimen  } -> ["s2t"]
      {:shimocha, :kamicha } -> ["s2k"]
      {:shimocha, :self    } -> ["s2u"]
      {:toimen,   :shimocha} -> ["t2s"]
      {:toimen,   :toimen  } -> ["toimen"]
      {:toimen,   :kamicha } -> ["t2k"]
      {:toimen,   :self    } -> ["t2u"]
      {:kamicha,  :shimocha} -> ["k2s"]
      {:kamicha,  :toimen  } -> ["k2t"]
      {:kamicha,  :kamicha } -> ["kamicha"]
      {:kamicha,  :self    } -> ["k2u"]
      {:self,     :shimocha} -> ["u2s"]
      {:self,     :toimen  } -> ["u2t"]
      {:self,     :kamicha } -> ["u2k"]
      {:self,     :self    } -> ["self"]
      _                      -> []
    end end) |> Enum.uniq()
  end

  def display_op(op) do
    case op do
      "+" -> "+"
      "-" -> "-"
      "*" -> "×"
      "/" -> "÷"
      "**" -> "^"
      "round" -> "↕"
      "round_up" -> "↑"
      "round_down" -> "↓"
      "floor_div" -> "÷"
      "mod" -> "%"
      "min" -> "min"
      "max" -> "max"
      _  -> ""
    end
  end

  def make_key(seat, from, to) do
    if from === nil or to === nil do
      "pot"
    else
      case {Utils.get_relative_seat(seat, from), Utils.get_relative_seat(seat, to)} do
        {:self, :self}         -> "self"
        {:self, :shimocha}     -> "u2s"
        {:self, :toimen}       -> "u2t"
        {:self, :kamicha}      -> "u2k"
        {:shimocha, :self}     -> "s2u"
        {:shimocha, :shimocha} -> "shimocha"
        {:shimocha, :toimen}   -> "s2t"
        {:shimocha, :kamicha}  -> "s2k"
        {:toimen, :self}       -> "t2u"
        {:toimen, :shimocha}   -> "t2s"
        {:toimen, :toimen}     -> "toimen"
        {:toimen, :kamicha}    -> "t2k"
        {:kamicha, :self}      -> "k2u"
        {:kamicha, :shimocha}  -> "k2s"
        {:kamicha, :toimen}    -> "k2t"
        {:kamicha, :kamicha}   -> "kamicha"
      end
    end
  end

  def key_title(players, seat, key) do
    u = Utils.get_seat(seat, :self)
    s = Utils.get_seat(seat, :shimocha)
    t = Utils.get_seat(seat, :toimen)
    k = Utils.get_seat(seat, :kamicha)
    dirs = Map.new(%{u: u, s: s, t: t, k: k}, fn {key, seat2} ->
      name = get_name(seat2, players)
      {key, if name == "" do Utils.get_seat(seat2, :self) |> Atom.to_string() |> String.capitalize() else name end}
    end)
    case key do
      "self"     -> dirs.u
      "shimocha" -> dirs.s
      "toimen"   -> dirs.t
      "kamicha"  -> dirs.k
      "t2u"      -> dirs.t <> " → " <> dirs.u
      "u2t"      -> dirs.u <> " → " <> dirs.t
      "k2s"      -> dirs.k <> " → " <> dirs.s
      "s2k"      -> dirs.s <> " → " <> dirs.k
      "k2u"      -> dirs.k <> " → " <> dirs.u
      "s2u"      -> dirs.s <> " → " <> dirs.u
      "s2t"      -> dirs.s <> " → " <> dirs.t
      "k2t"      -> dirs.k <> " → " <> dirs.t
      "u2k"      -> dirs.u <> " → " <> dirs.k
      "u2s"      -> dirs.u <> " → " <> dirs.s
      "t2s"      -> dirs.t <> " → " <> dirs.s
      "t2k"      -> dirs.t <> " → " <> dirs.k
      "pot"      -> "pot"
      _ ->
        IO.puts("score_window_component.ex: key_title/3 got unknown key #{key}")
        "TODO"
    end
  end

  def mini_highlight?(key, dir) do
    u = dir == :self
    s = dir == :shimocha
    t = dir == :toimen
    k = dir == :kamicha
    case key do
      "self"     -> u
      "shimocha" -> s
      "toimen"   -> t
      "kamicha"  -> k
      "t2u"      -> t or u
      "u2t"      -> u or t
      "k2s"      -> k or s
      "s2k"      -> s or k
      "k2u"      -> k or u
      "s2u"      -> s or u
      "s2t"      -> s or t
      "k2t"      -> k or t
      "u2k"      -> u or k
      "u2s"      -> u or s
      "t2s"      -> t or s
      "t2k"      -> t or k
      _ -> "TODO"
    end
  end

  def calculate_placements(players, delta_scores) do
    players
    |> Enum.map(fn {seat, player} -> {seat, player.score + Map.get(delta_scores, seat, 0)} end)
    |> Enum.sort_by(fn {_seat, score} -> -score end)
    |> Enum.zip(["1st", "2nd", "3rd", "4th"])
    |> Map.new(fn {{seat, _score}, place} -> {seat, place} end)
  end

  def handle_modal_event("ready_for_next_round", _assigns, socket) do
    if socket.assigns.seat != :spectator do
      GenServer.cast(socket.assigns.game_state, {:ready_for_next_round, socket.assigns.seat})
    end
    socket = assign(socket, :waiting_on_timer, true)
    socket = assign(socket, :prev_timer, socket.assigns.state.timer)
    {:halt, socket}
  end

  def handle_modal_event("toggle_next_dealer", _assigns, socket) do
    status = socket.assigns.state.players[socket.assigns.seat].status
    GenServer.cast(socket.assigns.game_state, {:toggle_next_dealer, socket.assigns.seat, "renchan" in status})
    {:halt, socket}
  end

  def handle_modal_event("arrow_hover", %{"key" => key}, socket) do
    socket = assign(socket, :arrow_hovered, key)
    {:halt, socket}
  end

  def handle_modal_event("arrow_hover_off", _assigns, socket) do
    socket = assign(socket, :arrow_hovered, nil);
    {:halt, socket}
  end

  def handle_modal_event(_event, _assigns, socket), do: {:cont, socket}
end
