defmodule RiichiAdvancedWeb.GettextHints do
  use Gettext, backend: RiichiAdvancedWeb.Gettext
  import RiichiAdvancedWeb.Translations

  def gettext_hints do
    # boolean values for mod config
    pt_noop("Display name of a possible value for a mod config variable.", "true")
    pt_noop("Display name of a possible value for a mod config variable.", "false")

    # seat values
    pt_noop("Display name of a directional player seat position.", "east")
    pt_noop("Display name of a directional player seat position.", "south")
    pt_noop("Display name of a directional player seat position.", "west")
    pt_noop("Display name of a directional player seat position.", "north")
    t_noop("1st")
    t_noop("2nd")
    t_noop("3rd")
    t_noop("4th")
    pt_noop("Text describing a line item of a transaction.", "From self")
    pt_noop("Text describing a line item of a transaction.", "From right")
    pt_noop("Text describing a line item of a transaction.", "From across")
    pt_noop("Text describing a line item of a transaction.", "From left")
    pt_noop("Text describing a line item of a transaction.", "To self")
    pt_noop("Text describing a line item of a transaction.", "To right")
    pt_noop("Text describing a line item of a transaction.", "To across")
    pt_noop("Text describing a line item of a transaction.", "To left")

    # rules tabs
    t_noop("Rules")
    t_noop("1 Han")
    t_noop("2 Han")
    t_noop("3 Han")
    t_noop("4 Han")
    t_noop("5 Han")
    t_noop("1 Fan")
    t_noop("2 Fan")
    t_noop("3 Fan")
    t_noop("4 Fan")
    t_noop("5 Fan")
    t_noop("6 Fan")
    t_noop("7 Fan")
    t_noop("8 Fan")
    t_noop("9 Fan")
    t_noop("10 Fan")
    t_noop("11 Fan")
    t_noop("12 Fan")
    t_noop("13 Fan")
    t_noop("Yakuman")

    # buttons
    t_noop("Chii")
    t_noop("Pon")
    t_noop("Kan")
    t_noop("Ankan")
    t_noop("Riichi")
    t_noop("Ron")
    t_noop("Tsumo")
    t_noop("Open Riichi")
    t_noop("Chow")
    t_noop("Pong")
    t_noop("Pung")
    t_noop("Kong")
    t_noop("Mah Jongg")

    # win screen stuff
    pt_noop("Text describing a win.", "Discard")
    pt_noop("Text describing a win.", "Draw")
    pt_noop("Text describing a win.", "Mangan")
    pt_noop("Text describing a win.", "Haneman")
    pt_noop("Text describing a win.", "Baiman")
    pt_noop("Text describing a win.", "Sanbaiman")
    pt_noop("Text describing a win.", "Kazoe Yakuman")
    pt_noop("Text describing a win.", "Han")
    pt_noop("Text describing a win.", "Fu")
    pt_noop("Text describing a win.", "Double Ron")
    pt_noop("Text describing a win.", "Triple Ron")
    pt_noop("Text describing a win.", "Sanchahou")
    pt_noop("Text describing a win.", "Ryuukyoku")
    pt_noop("Text describing a win.", "Nagashi Mangan")
    pt_noop("Text describing a win.", "Nagashi Yakuman")

    # denominations
    pt_noop("Name of a score denomination.", "Han")
    pt_noop("Name of a score denomination.", "Fu")
    pt_noop("Name of a score denomination.", "Fan")
    pt_noop("Name of a score denomination.", "Faan")
    pt_noop("Name of a score denomination.", "Tai")
    pt_noop("Name of a score denomination.", "Phán")
    pt_noop("Name of a score denomination.", "Mủn")
    pt_noop("Name of a score denomination.", "嘴")

    # misc messages
    t_noop("Running tenhou solver...")
    t_noop("Running joker solver...")

  end

end
