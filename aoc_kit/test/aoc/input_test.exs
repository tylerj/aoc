defmodule Aoc.InputTest do
  # Not async: these tests change env vars.
  use ExUnit.Case, async: false

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp_dir} do
    # Keep any real session cookie in the environment out of these tests.
    vars = ~w(LB_AOC_SESSION AOC_SESSION XDG_CONFIG_HOME)
    saved = Map.new(vars, &{&1, System.get_env(&1)})
    System.delete_env("LB_AOC_SESSION")
    System.delete_env("AOC_SESSION")
    System.put_env("XDG_CONFIG_HOME", Path.join(tmp_dir, "config"))

    on_exit(fn ->
      Enum.each(saved, fn
        {var, nil} -> System.delete_env(var)
        {var, value} -> System.put_env(var, value)
      end)
    end)

    %{cache_dir: Path.join(tmp_dir, "cache")}
  end

  test "returns a cached input without needing a session", %{cache_dir: cache_dir} do
    path = Aoc.Input.cache_path(2025, 3, cache_dir: cache_dir)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "cached\n")

    assert Aoc.input!(2025, 3, cache_dir: cache_dir) == "cached\n"
  end

  test "downloads with the session cookie and user agent, then caches", %{cache_dir: cache_dir} do
    base_url = serve_once(200, "1\n2\n3\n")
    opts = [cache_dir: cache_dir, base_url: base_url, session: "abc"]

    assert Aoc.input!(2025, 3, opts) == "1\n2\n3\n"
    assert_receive {:request, request}
    assert request =~ "GET /2025/day/3/input HTTP/1.1\r\n"
    assert request =~ ~r/^cookie: session=abc\r$/im
    assert request =~ ~r/^user-agent: github\.com\/tylerj\/aoc aoc_kit\r$/im
    assert File.read!(Aoc.Input.cache_path(2025, 3, cache_dir: cache_dir)) == "1\n2\n3\n"

    # The stub only answers once, so this call can only succeed from the cache.
    assert Aoc.input!(2025, 3, opts) == "1\n2\n3\n"
  end

  test "reads the session file, with or without a session= prefix", %{cache_dir: cache_dir} do
    File.mkdir_p!(Path.dirname(Aoc.Input.session_file()))
    File.write!(Aoc.Input.session_file(), "session=fromfile\n")

    Aoc.input!(2025, 4, cache_dir: cache_dir, base_url: serve_once(200, "x"))

    assert_receive {:request, request}
    assert request =~ ~r/^cookie: session=fromfile\r$/im
  end

  test "prefers the Livebook secret over the session file", %{cache_dir: cache_dir} do
    File.mkdir_p!(Path.dirname(Aoc.Input.session_file()))
    File.write!(Aoc.Input.session_file(), "fromfile")
    System.put_env("LB_AOC_SESSION", "fromlivebook")

    Aoc.input!(2025, 4, cache_dir: cache_dir, base_url: serve_once(200, "x"))

    assert_receive {:request, request}
    assert request =~ ~r/^cookie: session=fromlivebook\r$/im
  end

  test "explains a rejected cookie and caches nothing", %{cache_dir: cache_dir} do
    base_url = serve_once(400, "Puzzle inputs differ by user.")

    assert_raise RuntimeError, ~r/rejected the session cookie \(HTTP 400\).*expired/s, fn ->
      Aoc.input!(2025, 5, cache_dir: cache_dir, base_url: base_url, session: "stale")
    end

    refute File.exists?(Aoc.Input.cache_path(2025, 5, cache_dir: cache_dir))
  end

  test "explains how to provide a missing session", %{cache_dir: cache_dir} do
    assert_raise RuntimeError, ~r/No Advent of Code session cookie found/, fn ->
      Aoc.input!(2025, 6, cache_dir: cache_dir)
    end
  end

  test "doesn't request a puzzle before it unlocks", %{cache_dir: cache_dir} do
    assert_raise RuntimeError, ~r/isn't unlocked yet/, fn ->
      Aoc.input!(2099, 1, cache_dir: cache_dir, session: "abc")
    end
  end

  test "puzzles unlock at midnight US Eastern" do
    assert Aoc.Input.unlocks_at(2026, 4) == ~U[2026-12-04 05:00:00Z]
  end

  # A one-shot HTTP server that reports the raw request to the test process.
  defp serve_once(status, body) do
    {:ok, listen} = :gen_tcp.listen(0, [:binary, ip: {127, 0, 0, 1}, active: false])
    {:ok, port} = :inet.port(listen)
    test = self()

    spawn_link(fn ->
      {:ok, socket} = :gen_tcp.accept(listen)
      send(test, {:request, recv_headers(socket, "")})

      :ok =
        :gen_tcp.send(
          socket,
          "HTTP/1.1 #{status} Stub\r\ncontent-length: #{byte_size(body)}\r\n" <>
            "connection: close\r\n\r\n" <> body
        )

      :gen_tcp.close(socket)
      :gen_tcp.close(listen)
    end)

    "http://127.0.0.1:#{port}"
  end

  defp recv_headers(socket, acc) do
    if String.contains?(acc, "\r\n\r\n") do
      acc
    else
      {:ok, data} = :gen_tcp.recv(socket, 0, 5_000)
      recv_headers(socket, acc <> data)
    end
  end
end
