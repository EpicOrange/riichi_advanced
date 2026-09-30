defmodule Mix.Tasks.GenerateGettextHints do
  alias RiichiAdvanced.Constants
  use Mix.Task
  @impl Mix.Task
  def run(_args) do
    rulesets = for {_key, name, desc} <- Constants.available_rulesets(), do: [name, desc]
    unimplemented_rulesets = for {_key, name, desc} <- Constants.unimplemented_rulesets(), do: [name, desc]
    tutorials = for {_k, vs} <- Constants.tutorials(), {_, name, _} <- vs, do: [name]
    theme_colors = for {name, _, _} <- Constants.theme_colors(), do: [name]
    tile_colors = for {name, _, _} <- Constants.tile_colors(), do: [name]
    tablecloth_colors = for {name, _, _} <- Constants.tablecloth_colors(), do: [name]
    ai_names = Constants.ai_names()
    tips = RiichiAdvancedWeb.TipsComponent.tips()
    out = List.flatten([rulesets, unimplemented_rulesets, tutorials, theme_colors, tile_colors, tablecloth_colors, ai_names, tips, ""]) |> Enum.join("\n")
    File.write!("priv/gettext/strings.txt", out)
  end
end
