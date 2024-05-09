defmodule Plux.MixProject do
  use Mix.Project

  @version "1.0.0"
  @source_url "https://github.com/supranode/plux"

  def project do
    [
      app: :plux,
      description: "A set of extra Plug",
      version: @version,
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      package: package(),
      docs: docs()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {Plux.Application, []}
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "tmp"]
  defp elixirc_paths(_), do: ["lib"]

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:plug, "~> 1.15"},
      {:telemetry, "~> 1.0"},
      {:jason, "~> 1.0"},

      # Development dependencies
      {:ex_doc, ">= 0.0.0", only: :dev}
    ]
  end

  defp package do
    [
      organization: "supranode",
      links: %{"GitHub" => @source_url}
    ]
  end

  defp docs do
    [
      source_ref: "v#{@version}",
      source_url: @source_url
    ]
  end
end
