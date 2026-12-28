defmodule SquidRun.GameServerTest do
  use ExUnit.Case, async: true

  alias SquidRun.GameServer

  @run_phrase "Squiddy is on the run, Squiddy is on the run, Squiddy is on the run"
  @eat_phrase "Squiddy is going to eat, Squiddy is going to eat, Squiddy is going to eat"

  test "starts in idle with full energy and zero score" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)
    state = GameServer.get_state(pid)

    assert state.mode == :idle
    assert state.energy == 100
    assert state.score == 0
    assert state.seconds_alive == 0
    assert state.audio_command.action == "mute"
  end

  test "running drains energy, awards bonus points, and emits exact Run phrase" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)
    state = GameServer.set_mode(pid, :running)

    assert state.mode == :running
    assert state.audio_token == 1
    assert state.audio_command == %{action: "play_loop", mode: "running", text: @run_phrase}

    send(pid, :tick)
    after_tick = GameServer.get_state(pid)

    assert after_tick.energy == 90
    assert after_tick.score == 25
    assert after_tick.seconds_alive == 1
  end

  test "eating raises energy capped at 100, awards points, and emits exact Eat phrase" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)
    GameServer.set_mode(pid, :running)
    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 90

    eat_state = GameServer.set_mode(pid, :eating)
    assert eat_state.mode == :eating
    assert eat_state.audio_token == 2
    assert eat_state.audio_command == %{action: "play_loop", mode: "eating", text: @eat_phrase}

    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 98
    assert GameServer.get_state(pid).score == 35
    assert GameServer.get_state(pid).seconds_alive == 2

    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 100
    assert GameServer.get_state(pid).score == 45
  end

  test "sleeping raises energy capped at 100, awards points, and emits mute" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)
    GameServer.set_mode(pid, :running)
    send(pid, :tick)
    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 80

    sleep_state = GameServer.set_mode(pid, :sleeping)
    assert sleep_state.mode == :sleeping
    assert sleep_state.audio_command == %{action: "mute", mode: "sleeping", text: nil}

    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 92
    assert GameServer.get_state(pid).score == 60

    send(pid, :tick)
    assert GameServer.get_state(pid).energy == 100
  end

  test "idle gradually drains energy to 0, triggers game_over with mute, and ignores actions" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)

    for _ <- 1..25 do
      send(pid, :tick)
    end

    over = GameServer.get_state(pid)
    assert over.mode == :game_over
    assert over.energy == 0
    assert over.seconds_alive == 25
    assert over.score == 250
    assert over.audio_command == %{action: "mute", mode: "game_over", text: nil}

    # Further mode switches and ticks do not alter game_over state
    assert GameServer.set_mode(pid, :running).mode == :game_over
    send(pid, :tick)
    assert GameServer.get_state(pid).seconds_alive == 25
  end

  test "restart resets state cleanly" do
    {:ok, pid} = GameServer.start_session(tick_ms: 60_000)
    GameServer.set_mode(pid, :running)
    send(pid, :tick)

    restarted = GameServer.restart(pid)
    assert restarted.mode == :idle
    assert restarted.energy == 100
    assert restarted.score == 0
    assert restarted.seconds_alive == 0
    assert restarted.audio_command.action == "mute"
  end

  test "subscriber exit terminates the supervised GameServer" do
    parent = self()

    subscriber =
      spawn(fn ->
        receive do
          :stop -> send(parent, :stopped)
        end
      end)

    {:ok, pid} = GameServer.start_session(subscriber: subscriber, tick_ms: 60_000)
    ref = Process.monitor(pid)

    send(subscriber, :stop)
    assert_receive :stopped, 1_000
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}, 1_000
  end
end
