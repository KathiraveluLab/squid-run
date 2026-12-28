defmodule SquidRunWeb.SquidLiveTest do
  use SquidRunWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @run_phrase "Squiddy is on the run, Squiddy is on the run, Squiddy is on the run"
  @eat_phrase "Squiddy is going to eat, Squiddy is going to eat, Squiddy is going to eat"

  test "renders Squid Run and the three action buttons", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/")

    assert html =~ "Squid Run"
    assert has_element?(view, "#btn-run", "Run")
    assert has_element?(view, "#btn-eat", "Eat")
    assert has_element?(view, "#btn-sleep", "Sleep")
    assert has_element?(view, "#hud-energy", "100%")
  end

  test "clicking Run, Eat, and Sleep pushes expected squid_audio events", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#btn-run") |> render_click()

    assert_push_event(view, "squid_audio", %{
      token: 1,
      action: "play_loop",
      mode: "running",
      text: @run_phrase
    })

    view |> element("#btn-eat") |> render_click()

    assert_push_event(view, "squid_audio", %{
      token: 2,
      action: "play_loop",
      mode: "eating",
      text: @eat_phrase
    })

    view |> element("#btn-sleep") |> render_click()

    assert_push_event(view, "squid_audio", %{
      token: 3,
      action: "mute",
      mode: "sleeping",
      text: nil
    })
  end

  test "game over displays overlay with mute event and Play Again resets state", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    send(view.pid, {
      :game_state,
      %{
        mode: :game_over,
        energy: 0,
        score: 250,
        seconds_alive: 25,
        audio_token: 99,
        audio_command: %{action: "mute", mode: "game_over", text: nil}
      }
    })

    assert_push_event(view, "squid_audio", %{
      token: 99,
      action: "mute",
      mode: "game_over",
      text: nil
    })

    assert has_element?(view, "#game-over-overlay", "Game Over")
    assert has_element?(view, "#btn-restart", "Play Again")

    view |> element("#btn-restart") |> render_click()
    assert has_element?(view, "#hud-energy", "100%")
    assert has_element?(view, "#hud-score", "0")
    refute has_element?(view, "#game-over-overlay")
  end
end
