defmodule SquidRun.GameServer do
  @moduledoc """
  Per-session supervised GenServer managing Squiddy's state, energy level,
  survival score, monotonic audio token, and tick timer.
  """

  use GenServer, restart: :temporary

  @type mode :: :idle | :running | :eating | :sleeping | :game_over

  @run_phrase "Squiddy is on the run, Squiddy is on the run, Squiddy is on the run"
  @eat_phrase "Squiddy is going to eat, Squiddy is going to eat, Squiddy is going to eat"

  @default_tick_ms 1_000
  @max_energy 100

  defstruct mode: :idle,
            energy: @max_energy,
            score: 0,
            seconds_alive: 0,
            audio_token: 0,
            subscriber: nil,
            tick_ms: @default_tick_ms,
            timer_ref: nil

  @doc """
  Starts a supervised game session under `SquidRun.GameSupervisor`.
  """
  @spec start_session(keyword()) :: DynamicSupervisor.on_start_child()
  def start_session(opts \\ []) do
    DynamicSupervisor.start_child(SquidRun.GameSupervisor, {__MODULE__, opts})
  end

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts)
  end

  @doc """
  Returns a snapshot map of the current game state including the audio command.
  """
  @spec get_state(pid()) :: map()
  def get_state(pid) do
    GenServer.call(pid, :get_state)
  end

  @doc """
  Transitions Squiddy to `:running`, `:eating`, or `:sleeping`.
  Ignored once `:game_over` has been reached.
  """
  @spec set_mode(pid(), :running | :eating | :sleeping) :: map()
  def set_mode(pid, mode) when mode in [:running, :eating, :sleeping] do
    GenServer.call(pid, {:set_mode, mode})
  end

  @doc """
  Resets the game session back to `:idle` with full energy and zero score.
  """
  @spec restart(pid()) :: map()
  def restart(pid) do
    GenServer.call(pid, :restart)
  end

  @doc """
  Returns the exact audio command payload associated with the given mode.
  """
  @spec audio_command_for(mode()) :: %{
          action: String.t(),
          mode: String.t(),
          text: String.t() | nil
        }
  def audio_command_for(:running) do
    %{action: "play_loop", mode: "running", text: @run_phrase}
  end

  def audio_command_for(:eating) do
    %{action: "play_loop", mode: "eating", text: @eat_phrase}
  end

  def audio_command_for(:sleeping) do
    %{action: "mute", mode: "sleeping", text: nil}
  end

  def audio_command_for(:idle) do
    %{action: "mute", mode: "idle", text: nil}
  end

  def audio_command_for(:game_over) do
    %{action: "mute", mode: "game_over", text: nil}
  end

  @impl true
  def init(opts) do
    subscriber = Keyword.get(opts, :subscriber)
    tick_ms = Keyword.get(opts, :tick_ms, @default_tick_ms)

    if is_pid(subscriber) do
      Process.monitor(subscriber)
    end

    state = %__MODULE__{
      subscriber: subscriber,
      tick_ms: tick_ms,
      timer_ref: schedule_tick(tick_ms)
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, snapshot(state), state}
  end

  def handle_call({:set_mode, _mode}, _from, %__MODULE__{mode: :game_over} = state) do
    {:reply, snapshot(state), state}
  end

  def handle_call({:set_mode, mode}, _from, state) do
    updated = %{state | mode: mode, audio_token: state.audio_token + 1}
    snap = snapshot(updated)
    notify_subscriber(updated.subscriber, snap)
    {:reply, snap, updated}
  end

  def handle_call(:restart, _from, state) do
    cancel_timer(state.timer_ref)

    updated = %__MODULE__{
      mode: :idle,
      energy: @max_energy,
      score: 0,
      seconds_alive: 0,
      audio_token: state.audio_token + 1,
      subscriber: state.subscriber,
      tick_ms: state.tick_ms,
      timer_ref: schedule_tick(state.tick_ms)
    }

    snap = snapshot(updated)
    notify_subscriber(updated.subscriber, snap)
    {:reply, snap, updated}
  end

  @impl true
  def handle_info(:tick, %__MODULE__{mode: :game_over} = state) do
    {:noreply, %{state | timer_ref: nil}}
  end

  def handle_info(:tick, state) do
    {energy_delta, score_delta} = deltas_for(state.mode)
    new_energy = clamp(state.energy + energy_delta, 0, @max_energy)
    new_score = state.score + score_delta
    new_seconds = state.seconds_alive + 1

    updated =
      if new_energy <= 0 do
        %{
          state
          | mode: :game_over,
            energy: 0,
            score: new_score,
            seconds_alive: new_seconds,
            audio_token: state.audio_token + 1,
            timer_ref: nil
        }
      else
        %{
          state
          | energy: new_energy,
            score: new_score,
            seconds_alive: new_seconds,
            timer_ref: schedule_tick(state.tick_ms)
        }
      end

    notify_subscriber(updated.subscriber, snapshot(updated))
    {:noreply, updated}
  end

  def handle_info({:DOWN, _ref, :process, pid, _reason}, %__MODULE__{subscriber: pid} = state) do
    cancel_timer(state.timer_ref)
    {:stop, :normal, %{state | timer_ref: nil}}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  defp deltas_for(:running), do: {-10, 25}
  defp deltas_for(:idle), do: {-4, 10}
  defp deltas_for(:eating), do: {8, 10}
  defp deltas_for(:sleeping), do: {12, 10}

  defp clamp(value, min_val, max_val) do
    value |> max(min_val) |> min(max_val)
  end

  defp schedule_tick(tick_ms) do
    Process.send_after(self(), :tick, tick_ms)
  end

  defp cancel_timer(nil), do: :ok
  defp cancel_timer(ref), do: Process.cancel_timer(ref)

  defp snapshot(%__MODULE__{} = state) do
    %{
      mode: state.mode,
      energy: state.energy,
      score: state.score,
      seconds_alive: state.seconds_alive,
      audio_token: state.audio_token,
      audio_command: audio_command_for(state.mode)
    }
  end

  defp notify_subscriber(pid, snap) when is_pid(pid) do
    send(pid, {:game_state, snap})
  end

  defp notify_subscriber(_nil, _snap), do: :ok
end
