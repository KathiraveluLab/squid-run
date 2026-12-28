defmodule SquidRun.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      SquidRunWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:squid_run, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: SquidRun.PubSub},
      {DynamicSupervisor, name: SquidRun.GameSupervisor, strategy: :one_for_one},
      # Start a worker by calling: SquidRun.Worker.start_link(arg)
      # {SquidRun.Worker, arg},
      # Start to serve requests, typically the last entry
      SquidRunWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: SquidRun.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    SquidRunWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
