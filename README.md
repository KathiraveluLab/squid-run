# Squid Run

**Squid Run** is a colorful, browser-based arcade survival game built with **Elixir**, **Phoenix LiveView**, Tailwind CSS, custom animated SVG artwork, and the browser **Web Speech API**.

Keep **Squiddy** alive by balancing three actions (**Run**, **Eat**, and **Sleep**) before energy drains to `0%`. Each browser tab runs its own isolated, supervised `GenServer` (`SquidRun.GameServer`) under `SquidRun.GameSupervisor`, driving real-time energy updates, scoring, and synchronized spoken audio cues.

## How to Play

Your goal is to keep Squiddy's energy above `0%` for as long as possible and accumulate the highest score.

- If you do nothing (**Idle**), Squiddy's energy slowly decreases (`-4` energy/s, `+10` pts/s).
- Click **Run** to earn bonus points faster while burning energy.
- Click **Eat** or **Sleep** to refill Squiddy's energy (capped at `100%`).
- When energy reaches `0%`, the game ends, audio mutes automatically, and the **Game Over** screen shows your total survival time and score. Click **Play Again** to reset and start a new round.

### Controls & Mechanics

| Action | Energy / sec | Score / sec | Audio Behavior |
| :--- | :---: | :---: | :--- |
| **Idle** (starting state) | `-4` | `+10` | Muted |
| **Run** | `-10` | `+25` | Loops: *"Squiddy is on the run, Squiddy is on the run, Squiddy is on the run"* |
| **Eat** | `+8` (max `100`) | `+10` | Loops: *"Squiddy is going to eat, Squiddy is going to eat, Squiddy is going to eat"* |
| **Sleep** | `+12` (max `100`) | `+10` | Immediately mutes all audio |

*Note on audio:* Modern browsers may require a user click before allowing speech synthesis. Clicking **Run** or **Eat** starts the looping voice cue, and switching buttons immediately cancels the previous phrase so audio never overlaps. Clicking **Sleep** cuts playback to silence right away.

## Running Locally

### Prerequisites

- **Elixir** (`~> 1.17`) and **Erlang/OTP**

### Setup & Start

1. Install dependencies and build assets:

   ```bash
   mix setup
   ```

2. Start the Phoenix server:

   ```bash
   mix phx.server
   ```

   You can also start it inside IEx with `iex -S mix phx.server`.

3. Open [http://localhost:4000](http://localhost:4000) in your browser and play!

## Running Tests

Run the ExUnit and LiveView test suite with:

```bash
mix test
```

## Project Structure

- `lib/squid_run/game_server.ex` — Supervised per-session `GenServer` managing mode transitions, energy decay/recovery, survival score, monotonic audio tokens, and subscriber cleanup.
- `lib/squid_run_web/live/squid_live.ex` — LiveView interface rendering the animated SVG Squiddy, reactive ocean reef scenes, live HUD, controls, and Game Over overlay.
- `assets/js/hooks/squid_audio.js` — Client-side Phoenix LiveView hook controlling the Web Speech API loop and instant mute cancellation.
- `assets/css/app.css` — Tailwind CSS styles and keyframe animations for Squiddy, bubbles, speed streaks, snacks, and floating `Z` particles.
- `test/` — Unit tests for `GameServer`, LiveView interaction tests for `SquidLive`, and controller tests.

## Learn More About Phoenix

- Official website: https://www.phoenixframework.org/
- Guides: https://phoenix.hexdocs.pm/overview.html
- Docs: https://phoenix.hexdocs.pm
