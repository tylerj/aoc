defmodule AocTest do
  use ExUnit.Case, async: true

  doctest Aoc
  doctest Aoc.CharGrid

  test "summary/1 handles a single line and empty input" do
    assert Aoc.summary("abc\n") == "1 line × 3 chars"
    assert Aoc.summary("") == "empty input"
  end

  test "CharGrid renders back to the text it was built from" do
    text = "#.#\n.#.\n#.#"
    grid = Aoc.CharGrid.from_input(text <> "\n")

    assert to_string(grid) == text
    assert Aoc.CharGrid.adjacent_values(grid, {1, 1}, :intercardinal) == ~c"####"
  end
end
