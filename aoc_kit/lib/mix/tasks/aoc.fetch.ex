defmodule Mix.Tasks.Aoc.Fetch do
  @shortdoc "Downloads and caches a puzzle input"

  @moduledoc """
  Downloads and caches the input for a puzzle, so the notebook finds it ready.

      mix aoc.fetch 2026 4

  A cached input is never downloaded again. See `Aoc.Input` for where the
  cache and session cookie live.
  """

  use Mix.Task

  @impl true
  def run(args) do
    Mix.Task.run("app.start")

    case Enum.map(args, &Integer.parse/1) do
      [{year, ""}, {day, ""}] ->
        input =
          try do
            Aoc.Input.get!(year, day)
          rescue
            # The messages say what to do; a stacktrace would only bury them.
            error in RuntimeError -> Mix.raise(Exception.message(error))
          end

        Mix.shell().info("#{year} day #{day} input: #{Aoc.summary(input)}")
        Mix.shell().info("Cached at #{Aoc.Input.cache_path(year, day)}")

      _ ->
        Mix.raise("Usage: mix aoc.fetch YEAR DAY")
    end
  end
end
