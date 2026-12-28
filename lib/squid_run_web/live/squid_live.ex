defmodule SquidRunWeb.SquidLive do
  use SquidRunWeb, :live_view

  alias SquidRun.GameServer

  @impl true
  def mount(_params, _session, socket) do
    {game_pid, state} =
      if connected?(socket) do
        {:ok, pid} = GameServer.start_session(subscriber: self())
        {pid, GameServer.get_state(pid)}
      else
        {nil,
         %{
           mode: :idle,
           energy: 100,
           score: 0,
           seconds_alive: 0,
           audio_token: 0,
           audio_command: GameServer.audio_command_for(:idle)
         }}
      end

    socket =
      socket
      |> assign(:page_title, "Squid Run")
      |> assign(:game_pid, game_pid)
      |> assign_game_state(state)

    {:ok, socket}
  end

  @impl true
  def handle_event("run", _params, socket), do: transition_mode(socket, :running)
  def handle_event("eat", _params, socket), do: transition_mode(socket, :eating)
  def handle_event("sleep", _params, socket), do: transition_mode(socket, :sleeping)

  def handle_event("restart", _params, %{assigns: %{game_pid: pid}} = socket)
      when is_pid(pid) do
    state = GameServer.restart(pid)

    socket =
      socket
      |> assign_game_state(state)
      |> push_audio(state)

    {:noreply, socket}
  end

  def handle_event("restart", _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:game_state, state}, socket) do
    previous_mode = socket.assigns.mode
    socket = assign_game_state(socket, state)

    socket =
      if state.mode == :game_over and previous_mode != :game_over do
        push_audio(socket, state)
      else
        socket
      end

    {:noreply, socket}
  end

  defp transition_mode(%{assigns: %{game_pid: pid}} = socket, mode) when is_pid(pid) do
    state = GameServer.set_mode(pid, mode)

    socket =
      socket
      |> assign_game_state(state)
      |> push_audio(state)

    {:noreply, socket}
  end

  defp transition_mode(socket, _mode), do: {:noreply, socket}

  defp assign_game_state(socket, state) do
    socket
    |> assign(:mode, state.mode)
    |> assign(:energy, state.energy)
    |> assign(:score, state.score)
    |> assign(:seconds_alive, state.seconds_alive)
    |> assign(:audio_token, state.audio_token)
    |> assign(:audio_command, state.audio_command)
  end

  defp push_audio(socket, state) do
    push_event(socket, "squid_audio", %{
      token: state.audio_token,
      action: state.audio_command.action,
      mode: state.audio_command.mode,
      text: state.audio_command.text
    })
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div
      id="squid-game-stage"
      phx-hook="SquidAudio"
      data-mode={@mode}
      class={[
        "min-h-screen w-full transition-colors duration-700 px-4 py-6 sm:px-8 sm:py-8 flex flex-col items-center justify-center",
        stage_bg_class(@mode)
      ]}
    >
      <div class="w-full max-w-3xl space-y-5">
        <header class="flex flex-wrap items-center justify-between gap-4 rounded-3xl bg-white/85 backdrop-blur-md px-6 py-4 shadow-xl border-2 border-white/60">
          <div class="flex items-center gap-3">
            <div class="flex h-12 w-12 items-center justify-center rounded-2xl bg-gradient-to-br from-fuchsia-500 to-cyan-500 shadow-md">
              <svg viewBox="0 0 40 40" class="h-8 w-8" aria-hidden="true">
                <ellipse cx="20" cy="16" rx="11" ry="12" fill="#fdf2f8" />
                <circle cx="15" cy="17" r="2.5" fill="#0f172a" />
                <circle cx="25" cy="17" r="2.5" fill="#0f172a" />
                <path
                  d="M11 26 C10 32, 13 35, 14 35 M17 27 C17 33, 18 36, 18 36 M23 27 C23 33, 22 36, 22 36 M29 26 C30 32, 27 35, 26 35"
                  stroke="#fdf2f8"
                  stroke-width="3"
                  stroke-linecap="round"
                  fill="none"
                />
              </svg>
            </div>
            <div>
              <h1 class="text-2xl sm:text-3xl font-black tracking-tight text-slate-900">
                Squid Run
              </h1>
              <p class="text-xs font-semibold uppercase tracking-wider text-slate-600">
                {status_label(@mode)}
              </p>
            </div>
          </div>

          <div class="flex items-center gap-3">
            <div class="rounded-2xl bg-amber-100 border border-amber-300 px-4 py-2 text-center min-w-[96px]">
              <div class="text-[10px] font-bold uppercase tracking-wider text-amber-800">Score</div>
              <div id="hud-score" class="text-2xl font-black tabular-nums text-amber-950">
                {@score}
              </div>
            </div>
            <div class="rounded-2xl bg-cyan-100 border border-cyan-300 px-4 py-2 text-center min-w-[96px]">
              <div class="text-[10px] font-bold uppercase tracking-wider text-cyan-800">Alive</div>
              <div id="hud-seconds" class="text-2xl font-black tabular-nums text-cyan-950">
                {@seconds_alive}s
              </div>
            </div>
          </div>
        </header>

        <section class="rounded-3xl bg-white/85 backdrop-blur-md px-6 py-4 shadow-xl border-2 border-white/60 space-y-2">
          <div class="flex items-center justify-between text-sm font-bold text-slate-800">
            <span class="uppercase tracking-wider">Energy Level</span>
            <span id="hud-energy" class="text-lg font-black tabular-nums">{@energy}%</span>
          </div>
          <div class="h-6 w-full overflow-hidden rounded-full bg-slate-200 p-1 shadow-inner">
            <div
              id="energy-bar-fill"
              class={[
                "h-full rounded-full transition-all duration-500 ease-out",
                energy_bar_class(@energy)
              ]}
              style={"width: #{@energy}%"}
            >
            </div>
          </div>
          <div class="flex items-center justify-between text-xs font-semibold text-slate-600">
            <span>Audio: {audio_status_label(@mode)}</span>
            <span>{mode_tip(@mode)}</span>
          </div>
        </section>

        <main class={[
          "relative overflow-hidden rounded-[2rem] border-4 border-white/70 shadow-2xl h-[340px] sm:h-[380px] flex items-center justify-center transition-colors duration-700",
          reef_bg_class(@mode)
        ]}>
          <svg
            viewBox="0 0 800 380"
            class="absolute inset-0 h-full w-full pointer-events-none"
            preserveAspectRatio="xMidYMax slice"
            aria-hidden="true"
          >
            <defs>
              <linearGradient id="sun-ray" x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stop-color="#fef9c3" stop-opacity="0.38" />
                <stop offset="100%" stop-color="#fef9c3" stop-opacity="0" />
              </linearGradient>
            </defs>

            <%= if @mode != :sleeping and @mode != :game_over do %>
              <polygon points="120,0 240,0 320,380 40,380" fill="url(#sun-ray)" />
              <polygon points="480,0 620,0 710,380 420,380" fill="url(#sun-ray)" />
            <% end %>

            <%= if @mode == :sleeping do %>
              <circle cx="110" cy="60" r="3" fill="#fef08a" opacity="0.9" />
              <circle cx="240" cy="95" r="2" fill="#e0f2fe" opacity="0.8" />
              <circle cx="620" cy="65" r="3" fill="#fef08a" opacity="0.85" />
              <circle cx="710" cy="115" r="2.5" fill="#e0f2fe" opacity="0.75" />
              <circle cx="670" cy="52" r="26" fill="#fef9c3" opacity="0.9" />
              <circle cx="680" cy="44" r="22" fill="#1e1b4b" />
            <% end %>

            <path
              d="M0 325 Q120 295 250 328 T520 322 T800 330 L800 380 L0 380 Z"
              fill={if @mode == :sleeping, do: "#312e81", else: "#f59e0b"}
              opacity="0.75"
            />
            <path
              d="M0 342 Q180 318 370 348 T800 340 L800 380 L0 380 Z"
              fill={if @mode == :sleeping, do: "#1e1b4b", else: "#fbbf24"}
            />

            <g opacity={if @mode == :sleeping, do: "0.55", else: "0.95"}>
              <path
                d="M70 340 C65 300, 82 280, 74 250 C90 278, 88 308, 92 340 Z"
                fill="#fb7185"
              />
              <path
                d="M95 342 C100 308, 122 292, 118 265 C130 295, 115 316, 112 342 Z"
                fill="#f43f5e"
              />
              <path
                d="M680 340 C675 292, 658 272, 665 240 C648 275, 652 310, 658 340 Z"
                fill="#10b981"
              />
              <path
                d="M715 342 C725 305, 745 288, 738 258 C754 290, 736 318, 732 342 Z"
                fill="#34d399"
              />
              <circle cx="170" cy="340" r="14" fill="#c084fc" />
              <circle cx="192" cy="346" r="10" fill="#a855f7" />
              <circle cx="620" cy="342" r="16" fill="#38bdf8" />
            </g>

            <g class="anim-bubble-1">
              <circle cx="180" cy="310" r="8" fill="#ffffff" fill-opacity="0.45" />
            </g>
            <g class="anim-bubble-2">
              <circle cx="600" cy="320" r="11" fill="#ffffff" fill-opacity="0.4" />
            </g>
            <g class="anim-bubble-3">
              <circle cx="320" cy="300" r="6" fill="#ffffff" fill-opacity="0.5" />
            </g>

            <%= if @mode == :running do %>
              <line
                x1="120"
                y1="95"
                x2="250"
                y2="95"
                stroke="#fef08a"
                stroke-width="6"
                stroke-linecap="round"
                class="anim-streak-1"
              />
              <line
                x1="180"
                y1="175"
                x2="290"
                y2="175"
                stroke="#ffffff"
                stroke-width="5"
                stroke-linecap="round"
                class="anim-streak-2"
              />
              <line
                x1="130"
                y1="255"
                x2="260"
                y2="255"
                stroke="#fde047"
                stroke-width="6"
                stroke-linecap="round"
                class="anim-streak-3"
              />
              <circle
                cx="290"
                cy="240"
                r="9"
                fill="#e0f2fe"
                fill-opacity="0.7"
                class="anim-bubble-fast-1"
              />
              <circle
                cx="330"
                cy="260"
                r="6"
                fill="#ffffff"
                fill-opacity="0.75"
                class="anim-bubble-fast-2"
              />
            <% end %>
          </svg>

          <div class={["relative z-10", squid_motion_class(@mode)]}>
            <svg
              viewBox="0 0 260 240"
              class="h-56 w-56 sm:h-64 sm:w-64 drop-shadow-2xl"
              role="img"
              aria-label="Squiddy the squid"
            >
              <defs>
                <linearGradient id="squid-body" x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0%" stop-color={squid_color_top(@mode)} />
                  <stop offset="100%" stop-color={squid_color_bottom(@mode)} />
                </linearGradient>
              </defs>

              <g class={tentacle_motion_class(@mode)}>
                <path
                  d="M78 148 C58 178, 52 204, 68 214 C78 220, 82 204, 86 190"
                  stroke="url(#squid-body)"
                  stroke-width="16"
                  stroke-linecap="round"
                  fill="none"
                />
                <path
                  d="M98 156 C86 188, 86 218, 102 222 C112 224, 114 206, 116 188"
                  stroke="url(#squid-body)"
                  stroke-width="16"
                  stroke-linecap="round"
                  fill="none"
                />
                <path
                  d="M128 160 C124 192, 130 222, 142 222 C152 222, 150 202, 146 182"
                  stroke="url(#squid-body)"
                  stroke-width="16"
                  stroke-linecap="round"
                  fill="none"
                />
                <path
                  d="M158 156 C168 188, 174 218, 160 222 C150 224, 148 206, 148 188"
                  stroke="url(#squid-body)"
                  stroke-width="16"
                  stroke-linecap="round"
                  fill="none"
                />
                <path
                  d="M180 148 C202 178, 208 204, 192 214 C182 220, 178 204, 174 190"
                  stroke="url(#squid-body)"
                  stroke-width="16"
                  stroke-linecap="round"
                  fill="none"
                />
              </g>

              <polygon points="74,98 44,72 82,66" fill={squid_color_top(@mode)} />
              <polygon points="186,98 216,72 178,66" fill={squid_color_top(@mode)} />

              <ellipse cx="130" cy="100" rx="64" ry="70" fill="url(#squid-body)" />

              <circle cx="102" cy="58" r="9" fill="#ffffff" fill-opacity="0.32" />
              <circle cx="158" cy="52" r="7" fill="#ffffff" fill-opacity="0.28" />
              <circle cx="134" cy="40" r="11" fill="#ffffff" fill-opacity="0.22" />

              <%= cond do %>
                <% @mode == :sleeping -> %>
                  <path
                    d="M90 112 Q104 126 118 112"
                    stroke="#1e1b4b"
                    stroke-width="5"
                    stroke-linecap="round"
                    fill="none"
                  />
                  <path
                    d="M142 112 Q156 126 170 112"
                    stroke="#1e1b4b"
                    stroke-width="5"
                    stroke-linecap="round"
                    fill="none"
                  />
                  <path
                    d="M122 138 Q130 144 138 138"
                    stroke="#1e1b4b"
                    stroke-width="4"
                    stroke-linecap="round"
                    fill="none"
                  />
                <% @mode == :game_over -> %>
                  <g stroke="#1e1b4b" stroke-width="5" stroke-linecap="round">
                    <line x1="94" y1="100" x2="114" y2="120" />
                    <line x1="114" y1="100" x2="94" y2="120" />
                    <line x1="146" y1="100" x2="166" y2="120" />
                    <line x1="166" y1="100" x2="146" y2="120" />
                  </g>
                  <path
                    d="M112 144 Q121 134 130 144 T148 144"
                    stroke="#1e1b4b"
                    stroke-width="4"
                    stroke-linecap="round"
                    fill="none"
                  />
                <% @mode == :eating -> %>
                  <circle cx="104" cy="108" r="15" fill="#ffffff" />
                  <circle cx="156" cy="108" r="15" fill="#ffffff" />
                  <circle cx="108" cy="108" r="7" fill="#0f172a" />
                  <circle cx="160" cy="108" r="7" fill="#0f172a" />
                  <circle cx="111" cy="104" r="2.5" fill="#ffffff" />
                  <circle cx="163" cy="104" r="2.5" fill="#ffffff" />
                  <circle cx="82" cy="126" r="8" fill="#fb7185" fill-opacity="0.6" />
                  <circle cx="178" cy="126" r="8" fill="#fb7185" fill-opacity="0.6" />
                  <ellipse cx="130" cy="138" rx="14" ry="11" fill="#881337" />
                  <path
                    d="M120 142 Q130 148 140 142"
                    stroke="#fda4af"
                    stroke-width="5"
                    stroke-linecap="round"
                    fill="none"
                  />
                <% true -> %>
                  <circle cx="104" cy="108" r="16" fill="#ffffff" />
                  <circle cx="156" cy="108" r="16" fill="#ffffff" />
                  <circle
                    cx={if @mode == :running, do: "110", else: "105"}
                    cy="108"
                    r="8"
                    fill="#0f172a"
                  />
                  <circle
                    cx={if @mode == :running, do: "162", else: "157"}
                    cy="108"
                    r="8"
                    fill="#0f172a"
                  />
                  <circle
                    cx={if @mode == :running, do: "113", else: "108"}
                    cy="104"
                    r="3"
                    fill="#ffffff"
                  />
                  <circle
                    cx={if @mode == :running, do: "165", else: "160"}
                    cy="104"
                    r="3"
                    fill="#ffffff"
                  />
                  <circle cx="82" cy="126" r="8" fill="#fb7185" fill-opacity="0.45" />
                  <circle cx="178" cy="126" r="8" fill="#fb7185" fill-opacity="0.45" />
                  <path
                    d={
                      if @mode == :running,
                        do: "M114 134 Q130 156 146 134 Z",
                        else: "M116 136 Q130 150 144 136"
                    }
                    stroke="#0f172a"
                    stroke-width="4.5"
                    stroke-linecap="round"
                    fill={if @mode == :running, do: "#fef2f2", else: "none"}
                  />
              <% end %>

              <%= if @mode == :sleeping do %>
                <text
                  x="182"
                  y="74"
                  fill="#fef08a"
                  font-size="24"
                  font-weight="900"
                  class="anim-zzz-1"
                >
                  Z
                </text>
                <text
                  x="196"
                  y="64"
                  fill="#fde047"
                  font-size="20"
                  font-weight="900"
                  class="anim-zzz-2"
                >
                  z
                </text>
                <text
                  x="208"
                  y="54"
                  fill="#fef9c3"
                  font-size="16"
                  font-weight="900"
                  class="anim-zzz-3"
                >
                  z
                </text>
              <% end %>

              <%= if @mode == :eating do %>
                <g class="anim-snack-1">
                  <ellipse cx="212" cy="136" rx="14" ry="8" fill="#fb923c" />
                  <polygon points="224,136 236,127 236,145" fill="#f97316" />
                  <circle cx="205" cy="134" r="2" fill="#0f172a" />
                </g>
                <g class="anim-snack-2">
                  <ellipse cx="222" cy="108" rx="12" ry="7" fill="#fde047" />
                  <polygon points="233,108 243,100 243,116" fill="#eab308" />
                  <circle cx="216" cy="106" r="1.8" fill="#0f172a" />
                </g>
              <% end %>
            </svg>
          </div>

          <%= if @mode == :game_over do %>
            <div
              id="game-over-overlay"
              class="absolute inset-0 z-20 flex flex-col items-center justify-center bg-slate-950/70 backdrop-blur-sm p-6 text-center text-white space-y-4"
            >
              <h2 class="text-4xl font-black tracking-tight text-rose-300">Game Over</h2>
              <p class="max-w-sm text-base font-medium text-slate-100">
                Squiddy ran out of energy after surviving
                <span class="font-black text-cyan-300">{@seconds_alive}s</span>
                with a score of <span class="font-black text-amber-300">{@score}</span>.
              </p>
              <button
                id="btn-restart"
                type="button"
                phx-click="restart"
                class="cursor-pointer rounded-2xl bg-gradient-to-r from-cyan-400 to-fuchsia-500 px-8 py-3 text-lg font-black text-slate-950 shadow-xl hover:scale-105 active:scale-95 transition-transform"
              >
                Play Again
              </button>
            </div>
          <% end %>
        </main>

        <nav class="grid grid-cols-1 sm:grid-cols-3 gap-4" aria-label="Squiddy controls">
          <button
            id="btn-run"
            type="button"
            phx-click="run"
            disabled={@mode == :game_over}
            class={[
              "cursor-pointer rounded-3xl px-6 py-5 text-white shadow-xl border-4 transition-all duration-150 flex flex-col items-center gap-1 disabled:opacity-45 disabled:cursor-not-allowed hover:-translate-y-1 active:translate-y-0.5",
              "bg-gradient-to-br from-orange-500 via-rose-500 to-pink-600",
              if(@mode == :running,
                do: "border-yellow-300 scale-[1.03] ring-4 ring-yellow-300/60",
                else: "border-white/70"
              )
            ]}
          >
            <span class="text-2xl font-black tracking-wide uppercase">Run</span>
            <span class="text-xs font-bold text-orange-100">-10 Energy / s | +25 Pts / s</span>
          </button>

          <button
            id="btn-eat"
            type="button"
            phx-click="eat"
            disabled={@mode == :game_over}
            class={[
              "cursor-pointer rounded-3xl px-6 py-5 text-white shadow-xl border-4 transition-all duration-150 flex flex-col items-center gap-1 disabled:opacity-45 disabled:cursor-not-allowed hover:-translate-y-1 active:translate-y-0.5",
              "bg-gradient-to-br from-emerald-500 via-green-500 to-lime-500",
              if(@mode == :eating,
                do: "border-yellow-200 scale-[1.03] ring-4 ring-lime-200/70",
                else: "border-white/70"
              )
            ]}
          >
            <span class="text-2xl font-black tracking-wide uppercase">Eat</span>
            <span class="text-xs font-bold text-emerald-50">+8 Energy / s | +10 Pts / s</span>
          </button>

          <button
            id="btn-sleep"
            type="button"
            phx-click="sleep"
            disabled={@mode == :game_over}
            class={[
              "cursor-pointer rounded-3xl px-6 py-5 text-white shadow-xl border-4 transition-all duration-150 flex flex-col items-center gap-1 disabled:opacity-45 disabled:cursor-not-allowed hover:-translate-y-1 active:translate-y-0.5",
              "bg-gradient-to-br from-indigo-600 via-blue-700 to-violet-800",
              if(@mode == :sleeping,
                do: "border-sky-200 scale-[1.03] ring-4 ring-sky-200/60",
                else: "border-white/70"
              )
            ]}
          >
            <span class="text-2xl font-black tracking-wide uppercase">Sleep</span>
            <span class="text-xs font-bold text-indigo-100">+12 Energy / s | Mute Audio</span>
          </button>
        </nav>

        <footer class="text-center text-xs font-semibold text-white/90 drop-shadow">
          Keep Squiddy above 0% energy to stay alive and rack up points. Click Run or Eat to hear Squiddy, or Sleep to mute.
        </footer>
      </div>

      <Layouts.flash_group flash={@flash} />
    </div>
    """
  end

  defp stage_bg_class(:running), do: "bg-gradient-to-br from-cyan-500 via-teal-500 to-amber-400"
  defp stage_bg_class(:eating), do: "bg-gradient-to-br from-emerald-400 via-teal-400 to-cyan-500"

  defp stage_bg_class(:sleeping),
    do: "bg-gradient-to-br from-indigo-950 via-slate-900 to-violet-950"

  defp stage_bg_class(:game_over),
    do: "bg-gradient-to-br from-slate-800 via-purple-950 to-slate-900"

  defp stage_bg_class(_idle), do: "bg-gradient-to-br from-sky-400 via-cyan-500 to-indigo-500"

  defp reef_bg_class(:running), do: "bg-gradient-to-b from-cyan-300 via-teal-500 to-blue-700"
  defp reef_bg_class(:eating), do: "bg-gradient-to-b from-lime-200 via-emerald-400 to-teal-700"

  defp reef_bg_class(:sleeping),
    do: "bg-gradient-to-b from-indigo-950 via-indigo-900 to-slate-950"

  defp reef_bg_class(:game_over), do: "bg-gradient-to-b from-slate-700 via-slate-800 to-slate-950"
  defp reef_bg_class(_idle), do: "bg-gradient-to-b from-sky-300 via-cyan-500 to-blue-700"

  defp energy_bar_class(energy) when energy > 60 do
    "bg-gradient-to-r from-emerald-400 via-lime-400 to-teal-500"
  end

  defp energy_bar_class(energy) when energy > 30 do
    "bg-gradient-to-r from-amber-400 to-orange-500"
  end

  defp energy_bar_class(_energy) do
    "bg-gradient-to-r from-rose-500 to-red-600 animate-pulse"
  end

  defp squid_color_top(:running), do: "#fb7185"
  defp squid_color_top(:eating), do: "#f472b6"
  defp squid_color_top(:sleeping), do: "#a78bfa"
  defp squid_color_top(:game_over), do: "#94a3b8"
  defp squid_color_top(_idle), do: "#e879f9"

  defp squid_color_bottom(:running), do: "#f97316"
  defp squid_color_bottom(:eating), do: "#9333ea"
  defp squid_color_bottom(:sleeping), do: "#6366f1"
  defp squid_color_bottom(:game_over), do: "#475569"
  defp squid_color_bottom(_idle), do: "#7c3aed"

  defp squid_motion_class(:running), do: "anim-squid-running"
  defp squid_motion_class(:eating), do: "anim-squid-eating"
  defp squid_motion_class(:sleeping), do: "anim-squid-sleeping"
  defp squid_motion_class(:game_over), do: ""
  defp squid_motion_class(_idle), do: "anim-squid-idle"

  defp tentacle_motion_class(:running), do: "anim-tentacles-fast"
  defp tentacle_motion_class(:game_over), do: ""
  defp tentacle_motion_class(_other), do: "anim-tentacles"

  defp status_label(:idle), do: "Floating gently"
  defp status_label(:running), do: "Squiddy is on the run"
  defp status_label(:eating), do: "Squiddy is going to eat"
  defp status_label(:sleeping), do: "Squiddy is sleeping"
  defp status_label(:game_over), do: "Game Over"

  defp audio_status_label(:running), do: "Playing Run loop"
  defp audio_status_label(:eating), do: "Playing Eat loop"
  defp audio_status_label(:sleeping), do: "Muted (Sleeping)"
  defp audio_status_label(:game_over), do: "Muted (Game Over)"
  defp audio_status_label(_idle), do: "Ready (Muted)"

  defp mode_tip(:running), do: "Bonus points active"
  defp mode_tip(:eating), do: "Restoring energy"
  defp mode_tip(:sleeping), do: "Fastest recovery"
  defp mode_tip(:game_over), do: "Press Play Again"
  defp mode_tip(_idle), do: "Pick an action"
end
