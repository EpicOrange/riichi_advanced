defmodule RiichiAdvanced.AmericanMatchDefinitionTest do
  use ExUnit.Case, async: false

  alias RiichiAdvanced.GameState.American

  defp translate(spec) do
    [definition] = American.translate_american_match_definitions([spec])
    definition
  end

  test "zero in an American group means the white dragon" do
    assert ["dismantle_calls", [alternatives, 1]] = translate("000")
    assert alternatives == [["0z", "0z", "0z"]]
  end

  test "zero is preserved in a suited numeric group" do
    assert ["dismantle_calls", [alternatives, 4]] = translate("2024a")
    assert alternatives == ["unique", "nojoker", "0z", "2A", "2A", "4A"]
  end

  test "Z expands to all four winds rather than only east" do
    assert ["dismantle_calls", [alternatives, 1]] = translate("ZZZ")

    assert alternatives == [
             ["1z", "1z", "1z"],
             ["2z", "2z", "2z"],
             ["3z", "3z", "3z"],
             ["4z", "4z", "4z"]
           ]
  end
end
