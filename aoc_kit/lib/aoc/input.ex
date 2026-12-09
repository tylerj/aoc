defmodule Aoc.Input do
  @moduledoc """
  Fetches a puzzle input once and caches it outside the repo, at
  `~/.cache/advent_of_code_inputs/<year>/<day>.aocinput` (`$XDG_CACHE_HOME`
  is respected). That's the same cache the older `AdventOfCode.Input` uses.

  The session cookie comes from the first of these that is set:

    * the `:session` option
    * the `LB_AOC_SESSION` env var, which is how Livebook exposes a secret
      named `AOC_SESSION`
    * the `AOC_SESSION` env var
    * the file `~/.config/aoc/session` (`$XDG_CONFIG_HOME` is respected)

  The file works for both Livebook and `bin/new_day`, so it's the one to use.
  """

  @base_url "https://adventofcode.com"

  # AoC asks automated tools to identify themselves.
  @user_agent "github.com/tylerj/aoc aoc_kit"

  @doc """
  Returns the input for `year`/`day`, downloading and caching it on first use.

  Options: `:session`, `:cache_dir`, and `:base_url` (for tests).
  """
  @spec get!(pos_integer, pos_integer, keyword) :: String.t()
  def get!(year, day, opts \\ []) do
    path = cache_path(year, day, opts)

    if File.exists?(path) do
      File.read!(path)
    else
      input = download!(year, day, opts)
      write_atomically!(path, input)
      input
    end
  end

  @doc "Where the input for `year`/`day` is cached."
  @spec cache_path(pos_integer, pos_integer, keyword) :: Path.t()
  def cache_path(year, day, opts \\ []) do
    opts
    |> Keyword.get_lazy(:cache_dir, fn ->
      Path.join(System.get_env("XDG_CACHE_HOME", "~/.cache"), "advent_of_code_inputs")
    end)
    |> Path.join("#{year}/#{day}.aocinput")
    |> Path.expand()
  end

  @doc "Where the session cookie is read from when no env var or option provides one."
  @spec session_file() :: Path.t()
  def session_file do
    System.get_env("XDG_CONFIG_HOME", "~/.config")
    |> Path.join("aoc/session")
    |> Path.expand()
  end

  @doc """
  When a puzzle unlocks: midnight US Eastern. AoC pins that to UTC-5, and
  daylight saving time is over by December anyway.
  """
  @spec unlocks_at(pos_integer, pos_integer) :: DateTime.t()
  def unlocks_at(year, day) do
    DateTime.new!(Date.new!(year, 12, day), ~T[05:00:00], "Etc/UTC")
  end

  defp download!(year, day, opts) do
    unlocks_at = unlocks_at(year, day)

    if DateTime.compare(DateTime.utc_now(), unlocks_at) == :lt do
      raise "#{year} day #{day} isn't unlocked yet. It unlocks at #{unlocks_at} " <>
              "(midnight US Eastern), so its input wasn't requested."
    end

    session = session!(opts)
    url = "#{Keyword.get(opts, :base_url, @base_url)}/#{year}/day/#{day}/input"

    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)

    headers = [
      {~c"cookie", String.to_charlist("session=" <> session)},
      {~c"user-agent", String.to_charlist(@user_agent)}
    ]

    http_opts = [timeout: 30_000, connect_timeout: 10_000, ssl: ssl_opts()]
    request = {String.to_charlist(url), headers}

    case :httpc.request(:get, request, http_opts, body_format: :binary) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        body

      {:ok, {{_, status, _}, _headers, _body}} when status in [400, 401, 403, 500] ->
        raise "adventofcode.com rejected the session cookie (HTTP #{status}). It has " <>
                "probably expired: copy a fresh `session` cookie from your browser into " <>
                session_file() <> "."

      {:ok, {{_, status, _}, _headers, body}} ->
        raise "Fetching #{url} failed with HTTP #{status}: #{String.slice(body, 0, 200)}"

      {:error, reason} ->
        raise "Fetching #{url} failed: #{inspect(reason)}"
    end
  end

  defp session!(opts) do
    normalize(opts[:session]) ||
      normalize(System.get_env("LB_AOC_SESSION")) ||
      normalize(System.get_env("AOC_SESSION")) ||
      read_session_file() ||
      raise """
      No Advent of Code session cookie found. Copy the `session` cookie for
      adventofcode.com from your browser's dev tools into #{session_file()}
      (or add it as a Livebook secret named AOC_SESSION).
      """
  end

  defp read_session_file do
    case File.read(session_file()) do
      {:ok, contents} -> normalize(contents)
      {:error, _} -> nil
    end
  end

  # Accept the value with or without a leading "session=", and ignore whitespace.
  defp normalize(nil), do: nil

  defp normalize(value) do
    case value |> String.trim() |> String.replace_prefix("session=", "") do
      "" -> nil
      session -> session
    end
  end

  defp ssl_opts do
    [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      depth: 3,
      customize_hostname_check: [
        match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
      ]
    ]
  end

  # Write via a temp file so an interrupted download never leaves a partial input cached.
  defp write_atomically!(path, contents) do
    File.mkdir_p!(Path.dirname(path))
    tmp = path <> ".tmp"
    File.write!(tmp, contents)
    File.rename!(tmp, path)
  end
end
