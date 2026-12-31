defmodule RiichiAdvanced.YakuTest.Bloody30FaanYaku do
  use ExUnit.Case, async: true
  alias RiichiAdvanced.TestUtils, as: TestUtils

  @closed {"Concealed Hand", [1, "Faan"]}
  @seven {"Within Seven Tiles", [8, "Faan"]}
  @ten {"Within Ten Tiles", [5, "Faan"]}
  @no_honors {"No Honors or Flowers", [2, "Faan"]}

  test "b30fj - flower" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "16j", "7p", "8p", "4s", "4s", "4s", "1z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["18j", "2m", "3m", "8s"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "joker", "call_choice" => ["18j"]}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1z", "player" => 1, "tsumogiri" => false},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Flower", [1, "Faan"]}, @closed, @seven]
      }
    })
  end

  test "b30fj - no honors or flowers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "6j", "7p", "8p", "4s", "4s", "4s", "17j"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "9s", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [@no_honors, @closed, @seven]
      }
    })
  end

  test "b30fj - no jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "6p", "7p", "8p", "4s", "4s", "4s", "9s"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "8s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "9s", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "9s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"No Jokers", [2, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - terminal sequences" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "7m", "8m", "9m", "3p", "3p", "5s", "5s", "6j"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "6m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Terminal Sequences", [1, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - double terminal sequences" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "7m", "8m", "9m", "1p", "2p", "7p", "9p", "5s", "5s", "6j"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "6m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "3p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"All Sequences", [2, "Faan"]}, {"Double Number Sequences", [2, "Faan"]}, {"Double Terminal Sequences", [10, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - pure double terminal sequences" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "1m", "2m", "7m", "8m", "9m", "7m", "9m", "6p", "6p", "18j"],
        "south": ["2m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "6m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "3m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [
          {"All Sequences", [2, "Faan"]},
          {"One Voided Suit", [2, "Faan"]},
          {"Pure Double Terminal Sequences", [20, "Faan"]},
          @closed, @seven, @no_honors
        ]
      }
    })
  end

  test "b30fj - one voided suit" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "2m", "3m", "5m", "6m", "3p", "3p", "5p", "5p", "6j", "7p", "8p", "9p"],
        "south": ["1m", "4m", "7m", "2p", "4p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"One Voided Suit", [2, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - open nine gates" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "1m", "1z", "2m", "2m", "4m", "5m", "6m", "7m", "18j", "9m", "9m", "9m"],
        "south": ["1p", "2p", "4p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1p", "2p", "4p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1p", "2p", "3p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "1m", "3m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon", "call_choice" => ["1m", "1m"]}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Open Nine Gates", [20, "Faan"]}, {"Short Straight", [1, "Faan"]}, {"Two Pure Terminal Triplets", [2, "Faan"]}, @seven, @no_honors]
      }
    })
  end

  test "b30fj - jokerless nine gates" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "1m", "1m", "2m", "3m", "4m", "5m", "6m", "7m", "8m", "9m", "9m", "9m"],
        "south": ["1p", "2p", "4p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1p", "2p", "4p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1p", "2p", "3p", "7p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["1z", "1m", "2m"]
    }
    """, [
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "1m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Jokerless Nine Gates", [40, "Faan"]}, {"Pure Straight", [8, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - all green with green dragon" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2s", "2s", "2s", "2s", "3s", "3s", "4s", "4s", "6s", "6s", "6z", "6z", "14j"],
        "south": ["1p", "2p", "4p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1p", "2p", "4p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1p", "2p", "3p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["1z", "6s", "2m"]
    }
    """, [
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"All Green", [30, "Faan"]}, {"Mixed Flush", [5, "Faan"]}, {"Identical Sequences", [2, "Faan"]}, {"Green Dragon", [1, "Faan"]}, {"Four In Three", [5, "Faan"]}, @closed, @seven]
      }
    })
  end

  test "b30fj - all green without green dragon" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2s", "2s", "2s", "2s", "3s", "4s", "6s", "6s", "6s", "8s", "8s", "8s", "17j"],
        "south": ["1p", "2p", "4p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1p", "2p", "4p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1p", "2p", "3p", "7p", "5p", "8p", "5s", "7s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["1z", "6s", "2m"]
    }
    """, [
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"All Green", [30, "Faan"]}, {"Full Flush", [10, "Faan"]}, {"All Simples", [2, "Faan"]}, {"Three Concealed Triplets", [8, "Faan"]}, {"Four In Two", [2, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - daiminkan is open kong" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "3m", "3m", "5m", "6m", "3p", "4p", "4p", "5p", "6j", "7s", "8s", "9s"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "3m", "1z", "4m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "daiminkan", "call_choice" => ["3m", "3m", "3m"]}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Open Kong", [1, "Faan"]}, @seven, @no_honors]
      }
    })
  end

  test "b30fj - kakan is open kong" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "3m", "1z", "5m", "6m", "3p", "4p", "4p", "5p", "6j", "7s", "8s", "9s"],
        "south": ["1m", "2m", "7m", "2p", "5p", "8p", "3s", "6s", "8s", "9s", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "3m", "4m", "5m", "6m", "3m", "1z", "4m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "3m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "pon", "call_choice" => ["3m", "3m"]}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => false},
      %{"type" => "discard", "tile" => "4m", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5m", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6m", "player" => 3, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "kakan"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Open Kong", [1, "Faan"]}, @ten, @no_honors]
      }
    })
  end

  test "b30fj - ankan is closed kong" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "3m", "3m", "5m", "6m", "3p", "4p", "4p", "5p", "6j", "7s", "8s", "9s"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["3m", "1z", "4m", "8s"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan", "call_choice" => ["3m", "3m", "3m"]}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Concealed Kong", [2, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  test "b30fj - two shifted triplets" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "3m", "3m", "4m", "4m", "3p", "4p", "4p", "5p", "6j", "7s", "8s", "9s"],
        "south": ["1m", "2m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "2m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["1z", "4m", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "1z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "4m", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Two Pure Shifted Triplets", [2, "Faan"]}, @closed, @seven, @no_honors]
      }
    })
  end

  # TODO more tests

  test "b30fj - knitted straight" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "4m", "18j", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [@closed, {"Knitted Straight", [5, "Faan"]}, {"Thirteen Unconnected", [5, "Faan"]}, {"Within Seven Tiles", [8, "Faan"]}],
      }
    })
  end

  test "b30fj - small five pure shifted triplets" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "1p", "2p", "3p", "3p", "3p", "4p", "4p", "4p", "5p", "5p", "5p"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2p", "player" => 1, "tsumogiri" => false},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Small Five Pure Shifted Triplets", [25, "Faan"]}, {"All Triplets", [5, "Faan"]}, {"Four Concealed Triplets", [15, "Faan"]}, {"No Jokers", [2, "Faan"]}, {"Two Suji Triplets", [2, "Faan"]}, @closed, @seven, @no_honors],
      }
    })
  end

  test "b30fj - small five mixed shifted triplets" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "1p", "2s", "3m", "3m", "3m", "4p", "4p", "4p", "5s", "5s", "5s"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "2s", "player" => 1, "tsumogiri" => false},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Small Five Mixed Shifted Triplets", [20, "Faan"]}, {"All Triplets", [5, "Faan"]}, {"Four Concealed Triplets", [15, "Faan"]}, {"No Jokers", [2, "Faan"]}, {"Two Suji Triplets", [2, "Faan"]}, @closed, @seven, @no_honors],
      }
    })
  end

  test "b30fj - three suji triplets" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "1p", "4p", "4p", "4p", "7p", "7p", "2s", "2s", "2s", "6z", "6z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "7p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "7p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Three Suji Triplets", [10, "Faan"]}, {"Three Concealed Triplets", [8, "Faan"]}, {"All Triplets", [5, "Faan"]}, {"No Jokers", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - seven pairs with jokers works" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "3p", "3p", "4s", "4s", "5s", "4z", "10j", "6z", "14j", "7z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "5s", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5s", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Seven Pairs", [5, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - three duplicate pairs" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "3p", "3p", "3p", "3p", "7s", "7s", "7s", "7s", "6z", "6z", "6z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Three Duplicate Pairs", [30, "Faan"]}, {"Seven Pairs", [5, "Faan"]}, {"No Jokers", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 13-wait thirteen orphans with no jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "9m", "1p", "9p", "1s", "9s", "1z", "2z", "3z", "4z", "0z", "6z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Thirteen Orphans", [30, "Faan"]}, {"No Jokers", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 13-wait thirteen orphans with 1 joker" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "9m", "1p", "16j", "1s", "9s", "1z", "2z", "3z", "4z", "0z", "6z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Thirteen Orphans", [30, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 13-wait thirteen orphans with 2 jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "9m", "1p", "16j", "17j", "9s", "1z", "2z", "3z", "4z", "0z", "6z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Thirteen Orphans", [25, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 13-wait thirteen orphans with 3 jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "18j", "1p", "16j", "17j", "9s", "1z", "2z", "3z", "4z", "0z", "6z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Thirteen Orphans", [25, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 13-wait thirteen orphans with 4 jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1m", "18j", "1p", "16j", "17j", "9s", "1z", "15j", "3z", "4z", "0z", "6z", "7z"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "3m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Thirteen Orphans", [20, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - ryanpeikou with joker" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "3p", "3p", "4p", "4p", "7s", "7s", "8s", "8s", "9s", "9s", "14j"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "8s", "2m", "3m", "5m", "6m"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "2m", "3m", "5m", "6m"],
        "north": ["1m", "4m", "7m", "3p", "6p", "8p", "3s", "6s", "9s", "2m", "3m", "5m", "6m"]
      },
      "starting_draws": ["2m", "6z", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6z", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Double Identical Sequences", [10, "Faan"]}, {"All Sequences", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - big wheels with joker" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "3p", "3p", "4p", "4p", "5p", "5p", "6p", "6p", "7p", "16j", "8p"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "6p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "6p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "8p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "8p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Seven Consecutive Pairs", [25, "Faan"]}, {"Seven Pairs", [5, "Faan"]}, {"All Simples", [2, "Faan"]}, {"Full Flush", [10, "Faan"]}, {"No Honors or Flowers", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 223344 445566 6 6" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "3p", "3p", "4p", "4p", "4p", "4p", "5p", "5p", "6p", "6p", "6p"],
        "south": ["1m", "4m", "7m", "2p", "5p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "6p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "6p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"All Sequences", [2, "Faan"]}, {"All Simples", [2, "Faan"]}, {"Pure Double Identical Sequences", [15, "Faan"]}, {"Four In Four", [15, "Faan"]}, {"Full Flush", [10, "Faan"]}, {"No Jokers", [2, "Faan"]}, @closed, @seven, @no_honors],
      }
    })
  end

  test "b30fj - 223344 4455666 5" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "3p", "3p", "4p", "4p", "4p", "4p", "5p", "5p", "6p", "6p", "6p"],
        "south": ["1m", "4m", "7m", "2p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "5p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"All Simples", [2, "Faan"]}, {"Full Flush", [10, "Faan"]}, {"No Honors or Flowers", [2, "Faan"]}, {"No Jokers", [2, "Faan"]}, {"Small Three Pure Shifted Triplets", [5, "Faan"]}, {"Four In Three", [5, "Faan"]}, {"Identical Sequences", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - 111 123 33 345 555" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["1p", "1p", "1p", "1p", "2p", "3p", "3p", "3p", "3p", "4p", "5p", "5p", "5p"],
        "south": ["1m", "4m", "7m", "2p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "2p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "2p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["2m", "5p", "8s"]
    }
    """, [
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "5p", "player" => 1, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ron"}, nil, nil, nil]}
    ], %{
      east: %{
        yaku: [{"Full Flush", [10, "Faan"]}, {"No Honors or Flowers", [2, "Faan"]}, {"No Jokers", [2, "Faan"]}, {"Four In Three", [5, "Faan"]}, {"Two Concealed Triplets", [2, "Faan"]}, @closed, @seven],
      }
    })
  end

  test "b30fj - replacement invalidates tenhou" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "2p", "2p", "4p", "5p", "6p", "7p", "8p", "9p", "7z", "7z", "7z"],
        "south": ["1m", "4m", "7m", "3p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "3p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["6z", "14j", "8s"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"After a Replacement", [2, "Faan"]}, {"After a Kong", [2, "Faan"]}, {"Concealed Kong", [2, "Faan"]}, {"Fully Concealed Hand", [2, "Faan"]}, {"Mixed Flush", [5, "Faan"]}, {"Red Dragon", [1, "Faan"]}, {"Short Straight", [1, "Faan"]}, {"Two Concealed Triplets", [2, "Faan"]}, @seven],
      }
    })
  end

  test "b30fj - two replacements" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "2p", "2p", "4p", "5p", "6p", "7p", "8p", "9p", "7z", "7z", "7z"],
        "south": ["1m", "4m", "7m", "3p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "3p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["6z", "7z", "14j", "8s"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"After Multiple Replacements", [4, "Faan"]}, {"Two Kongs", [5, "Faan"]}, {"After a Kong", [2, "Faan"]}, {"Fully Concealed Hand", [2, "Faan"]}, {"Mixed Flush", [5, "Faan"]}, {"Red Dragon", [1, "Faan"]}, {"Short Straight", [1, "Faan"]}, {"Two Concealed Triplets", [2, "Faan"]}, @seven],
      }
    })
  end

  test "b30fj - two replacements counter gets erased" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["2p", "2p", "2p", "2p", "4p", "5p", "6p", "7p", "8p", "9p", "7z", "7z", "7z"],
        "south": ["1m", "4m", "7m", "3p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "3p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["6z", "7z", "2m", "0z", "0z", "0z", "14j", "8s"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "2m", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 3, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Two Kongs", [5, "Faan"]}, {"Fully Concealed Hand", [2, "Faan"]}, {"Mixed Flush", [5, "Faan"]}, {"Red Dragon", [1, "Faan"]}, {"Short Straight", [1, "Faan"]}, {"Two Concealed Triplets", [2, "Faan"]}, @seven],
      }
    })
  end

  test "b30fj - lots of jokers" do
    TestUtils.test_yaku_advanced("bloody30faan", [], [], """
    {
      "starting_hand": {
        "east": ["3m", "3m", "4m", "5m", "5m", "5s", "6s", "7s", "10j", "18j", "17j", "3j", "14j"],
        "south": ["1m", "4m", "7m", "3p", "7p", "8p", "2s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "west": ["1m", "4m", "7m", "3p", "7p", "8p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"],
        "north": ["1m", "4m", "7m", "3p", "7p", "9p", "3s", "6s", "9s", "1z", "2z", "3z", "4z"]
      },
      "starting_draws": ["0z", "0z", "0z", "0z", "2s", "6z"]
    }
    """, [
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "ankan"}, nil, nil, nil]},
      %{"type" => "discard", "tile" => "0z", "player" => 0, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 1, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 2, "tsumogiri" => true},
      %{"type" => "discard", "tile" => "0z", "player" => 3, "tsumogiri" => true},
      %{"type" => "buttons_pressed", "buttons" => [%{"button" => "tsumo"}, nil, nil, nil]},
    ], %{
      east: %{
        yaku: [{"Identical Sequences", [2, "Faan"]}, {"Short Straight", [1, "Faan"]}, {"All Sequences", [2, "Faan"]}, {"Fully Concealed Hand", [2, "Faan"]}, @seven],
      }
    })
  end

end
