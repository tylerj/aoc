defmodule AocKit.MixProject do
  use Mix.Project

  # Helpers shared by the Livebook notebooks. Each notebook installs this as a
  # path dependency in its setup cell; see the README's Livebook section.
  def project do
    [
      app: :aoc_kit,
      version: "0.1.0",
      elixir: "~> 1.15",
      start_permanent: Mix.env() == :prod,
      deps: []
    ]
  end

  def application do
    [extra_applications: [:inets, :ssl, :public_key]]
  end
end
