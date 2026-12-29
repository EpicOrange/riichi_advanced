defmodule RiichiAdvanced.YakuTest.AkaKinMechanicsTest do
  use ExUnit.Case, async: true
  alias RiichiAdvanced.TestUtils, as: TestUtils

  test "aka kin - three aka 5 all stars as only yaku" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "0m", "6m", "7m", "0p", "6p", "7p", "4s", "0s", "6z", "6z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "6s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Aka", [3, "Han", 3, "⛀"]}, {"All Stars", [1, "Han"]}]
      }
    }, %{shuugi: [103, 97, 100, 100]})
  end

  test "aka kin - three aka 3 all stars as only yaku" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "03m", "5m", "6m", "7m", "2p", "03p", "4p", "03s", "4s", "6z", "6z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "5s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Aka", [3, "Han", 3, "⛀"]}, {"All Stars", [1, "Han"]}]
      }
    }, %{shuugi: [103, 97, 100, 100]})
  end

  test "aka kin - three kin 5 all stars doesn't work with closed hand" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "35m", "6m", "7m", "35p", "6p", "7p", "4s", "35s", "4z", "4z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "6s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Pinfu", [1, "Han"]}]
      }
    }, %{shuugi: [100, 100, 100, 100]})
  end

  test "aka kin - three kin 5 all stars as only yaku" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["2m", "2m", "5m", "6m", "37m", "6p", "37p", "8p", "5s", "6s", "5z", "6z", "6z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "2m", "37s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "5z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "37s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Kin", [3, "Han", 3, "⛀"]}, {"All Stars", [1, "Han"]}]
      }
    }, %{shuugi: [103, 97, 100, 100]})
  end

  test "aka kin - three kin 5 big all stars as only yaku" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["35m", "6m", "37m", "0p", "35p", "6p", "37p", "8p", "35s", "6s", "5z", "6z", "6z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", ["55p", "rainbow"], "37s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => ["55p", "rainbow"], "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "5z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "37s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Kin", [6, "Han", 6, "⛀"]}, {"Big All Stars", [3, "Han"]}]
      }
    }, %{shuugi: [106, 94, 100, 100]})
  end

  test "aka kin - yakuman all stars open" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["35m", "6m", "37m", "35p", "6p", "37p", "35s", "6s", "37s", "4z", "34z", "2m", "5z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "4z", "5z", "6z", "6z", "36z"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "5z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "5z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 3, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Kin", [8, "⛀"]}, {"Yakuman All Stars", [1, "★"]}]
      }
    }, %{shuugi: [140, 86, 87, 87]}) # 8 from kin, 5 for yakuman, 1 from kin pei as a pon but from south only
  end

  test "aka kin - yakuman all stars closed" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["03m", "4m", "0m", "03p", "4p", "0p", "03s", "4s", "0s", ["57z", "orange"], "6m", "7m", "4z"],
        "south": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["1m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["1m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "6z", "6z", "6z", "9z"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "riichi"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 3, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Aka", [8, "⛀"]}, {"Yakuman All Stars", [1, "★"]}]
      }
    }, %{shuugi: [139, 87, 87, 87]}) # 8 from aka, 5 for yakuman
  end

  test "aka kin - can call aka chun as chun" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "35p", "6p", "7p", "1m", "1z", "7z", "7z"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "north": ["2m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"]
      },
      "starting_draws": ["2z", ["57z", "orange"], "1m"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => ["57z", "orange"], "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Chun", [1, "Han"]}, {"Kin", [1, "Han", 1, "⛀"]}]
      }
    }, %{shuugi: [101, 99, 100, 100]})
  end

  test "aka kin - cannot call aka chun as five" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "35p", "6p", "7p", "1m", "1z", "5s", "35s"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "north": ["2m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"]
      },
      "starting_draws": ["2z", ["57z", "orange"], "1m"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => ["57z", "orange"], "player" => 1, "tsumogiri" => true},
    ], :no_buttons)
  end

  test "aka kin - cannot win off aka chun as five" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "4m", "6m", "7m", "8m", "9m", "35p", "6p", "7p", "5s", "35s"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"],
        "north": ["2m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "6z"]
      },
      "starting_draws": ["2z", ["57z", "orange"], "1m"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => ["57z", "orange"], "player" => 1, "tsumogiri" => true},
    ], :no_buttons)
  end

  test "aka kin - prismatic 5p is aka when closed and doesn't count for all stars" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "0m", "6m", "7m", ["55p", "rainbow"], "6p", "7p", "4s", "0s", "4z", "4z"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "north": ["2m", "3m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"]
      },
      "starting_draws": ["2z", "6s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Aka", [3, "Han", 3, "⛀"]}, {"Pinfu", [1, "Han"]}]
      }
    }, %{shuugi: [103, 97, 100, 100]})
  end

  test "aka kin - prismatic 5p is yaku when open and doesn't count for all stars" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "03m", "35m", "6m", "7m", ["55p", "rainbow"], "6p", "7p", "5s", "35s", "2z", "34z", "4z"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"],
        "north": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"]
      },
      "starting_draws": ["2z", "3z", "4z", "3m"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4z", "player" => 2, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Kin", [3, "Han", 3, "⛀"]}, {"Prismatic Five", [1, "Han"]}]
      }
    }, %{shuugi: [104, 97, 99, 100]})
  end

  test "aka kin - gold pei in a kan takes shuugi from everyone" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "03m", "35m", "6m", "7m", ["55p", "rainbow"], "6p", "7p", "5s", "35s", "4z", "34z", "4z"],
        "south": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"],
        "west": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"],
        "north": ["2m", "4m", "8m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "5z", "6z", "7z"]
      },
      "starting_draws": ["2z", "3z", "4z", "3m"],
      "starting_dead_wall": ["2z"]
    }
    """, [
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4z", "player" => 2, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "daiminkan"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "2z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Kin", [3, "Han", 3, "⛀"]}, {"Prismatic Five", [1, "Han"]}]
      }
    }, %{shuugi: [106, 96, 99, 99]})
  end

  test "aka kin - kazoe" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "3p", "3p", "4p", "4p", "0p", "35p", "6p", "6p", "7p", "7p", "8p"],
        "south": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["3z", "8p"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "riichi"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "3z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Double Riichi", [2, "Han"]}, {"Ippatsu", [1, "Han", 1, "⛀"]}, {"Aka", [1, "Han", 1, "⛀"]}, {"Pinfu", [1, "Han"]}, {"Tanyao", [1, "Han"]}, {"Ryanpeikou", [3, "Han"]}, {"Chinitsu", [6, "Han"]}],
        minipoints: 30,
        score: 48000
      }
    }, %{shuugi: [102, 98, 100, 100]}) # no yakuman chips
  end

  test "aka kin - maneman" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "south": ["1m", "2m", "3m", "5m", "6m", "7m", "0p", "6p", "7p", "4s", "0s", "6z", "6z"],
        "west": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "2m", "4m", "6m", "3p", "7p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": [
        "8m", "8m", "1s", "1s",
        "9m", "9m", "1s", "1s",
        "9m", "9m", "2s", "2s",
        "3p", "3p", "2s", "2s",
        "6p", "6p", "4s", "4s",
        "8p", "8p", "6s"
      ]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "riichi"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "8m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 2, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [nil, %{"button" => "ron"}, nil, nil]}
    ], %{
      south: %{
        yaku: [{"Aka", [2, "⛀"]}, {"Maneman", [5, "Han"]}],
        minipoints: 40,
        score: 8000
      }
    }, %{
      delta_scores: [-8000, 8000, 0, 0],
      shuugi: [98, 102, 100, 100]
    })
  end

  test "aka kin - maneyakuman" do
    TestUtils.test_yaku_advanced("aka_kin", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "4m", "6m", "7m", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "south": ["1m", "2m", "3m", "5m", "6m", "7m", "0p", "6p", "7p", "4s", "0s", "6z", "6z"],
        "west": ["1m", "2m", "3m", "4m", "6m", "7m", "1p", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "2m", "4m", "6m", "3p", "7p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": [
        "8m", "8m", "1s", "1s",
        "9m", "9m", "1s", "1s",
        "9m", "9m", "2s", "2s",
        "3p", "3p", "2s", "2s",
        "6p", "6p", "3s", "4s",
        "8p", "8p", "4s", "4s",
        "9p", "9p", "8s", "8s",
        "9p", "9p", "8s", "8s",
        "6z", "36z", "8m", "8m",
        "7z", "7z", "7s", "37s",
        "7s", "7s", "1p", "1p",
        "5z", "5z", "6s"
      ]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "riichi"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "8m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9p", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9p", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "36z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8m", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8m", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7s", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "37s", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7s", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7s", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1p", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1p", "player" => 3, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 2, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [nil, %{"button" => "ron"}, nil, nil]}
    ], %{
      south: %{
        yaku: [{"Aka", [2, "⛀"]}, {"Maneyakuman", [13, "Han"]}],
        minipoints: 40,
        score: 32000
      }
    }, %{
      delta_scores: [-32000, 32000, 0, 0],
      shuugi: [98, 102, 100, 100]
    })
  end

end
