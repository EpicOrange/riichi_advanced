defmodule Mix.Tasks.GenerateGettextHints do
  alias RiichiAdvanced.Constants
  use Mix.Task
  @impl Mix.Task
  def run(_args) do
    rulesets = for {_key, name, desc} <- Constants.available_rulesets(), do: [name <> "|Name of a mahjong ruleset.", desc <> "|Description of a mahjong ruleset."]
    unimplemented_rulesets = for {_key, name, desc} <- Constants.unimplemented_rulesets(), do: [name <> "|Name of a mahjong ruleset.", desc <> "|Description of a mahjong ruleset."]
    tutorials = for {_k, vs} <- Constants.tutorials(), {_, name, _} <- vs, do: [name <> "|Display name of a tutorial."]
    theme_colors = for {name, _, _} <- Constants.theme_colors(), do: [name <> "|Display name of a color in a dropdown."]
    tile_colors = for {name, _, _} <- Constants.tile_colors(), do: [name <> "|Display name of a color in a dropdown."]
    tablecloth_colors = for {name, _, _} <- Constants.tablecloth_colors(), do: [name <> "|Display name of a color in a dropdown."]
    ai_names = Constants.ai_names() |> Enum.map(fn name -> name <> "|Name of an AI player." end)
    tips = RiichiAdvancedWeb.RoomComponents.tips() |> Enum.map(fn name -> name <> "|Text of a game tip." end)
    out = List.flatten([rulesets, unimplemented_rulesets, tutorials, theme_colors, tile_colors, tablecloth_colors, ai_names, tips, ""]) |> Enum.join("\n")
    File.write!("priv/gettext/strings.txt", out)
  end
end
