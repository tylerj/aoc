defmodule Aoc do
  @moduledoc "Helpers for solving Advent of Code puzzles in Livebook."

  @doc """
  Returns the puzzle input for `year`/`day`, downloading and caching it on
  first use. See `Aoc.Input` for where the cache and session cookie live.
  """
  defdelegate input!(year, day, opts \\ []), to: Aoc.Input, as: :get!

  @doc """
  Describes an input's shape in one line. Unlike the input itself, this is
  safe to keep in a notebook's saved output.

      iex> Aoc.summary("#..\\n.#.\\n..#\\n")
      "3 lines × 3 chars"

      iex> Aoc.summary("1-3\\n10-200\\n")
      "2 lines, 3–6 chars each"
  """
  @spec summary(String.t()) :: String.t()
  def summary(input) do
    lines = String.split(input, "\n", trim: true)
    count = pluralize(length(lines), "line")

    case lines |> Enum.map(&String.length/1) |> Enum.min_max(fn -> nil end) do
      nil -> "empty input"
      {width, width} -> "#{count} × #{pluralize(width, "char")}"
      {min, max} -> "#{count}, #{min}–#{max} chars each"
    end
  end

  defp pluralize(1, noun), do: "1 #{noun}"
  defp pluralize(n, noun), do: "#{n} #{noun}s"
end
