# lolalolxd

A **100% pure Blood** native Windows desktop companion and toggleable live HUD overlay for **League of Legends**, built exclusively with Blood first-party packages (`ui`, `ui.app`, `image`, `math`).

Zero HTML/JS/CSS, zero WebView2/Electron/Node.js, and fully compliant with Riot Games' Third-Party Developer Policies.

## Features

- **Pure Blood Real-Time 3D & Motion**: Rotating 3D octahedron relic with gyroscopic rings, a 3D matchup duel arena inside the Win Rate arc gauge, animated Bezier rune conduits, and spring-physics transitions.
- **Live Artwork & Assets**: Pure-Blood JPEG/PNG decoding for Riot Champion splash art, portraits, items, spells, runes, and bundled OFL typography (`Inter`, `Barlow Condensed`, `JetBrains Mono`).
- **Non-Blocking Dual-Worker Architecture**: Background OS threads handle HTTP, OP.GG, Data Dragon, and LCU polling plus image decoding so the UI stays at 60+ FPS.
- **Multi-Window Desktop + Translucent Overlay HUD**: Separate click-through DirectComposition overlay (`WinId.Hud`) with configurable opacity, anchor position, live KP%, recall readiness, CS/level diff, and objective alerts — zero DirectX hooks.
- **Instant `Ctrl+K` Command Palette**: Fuzzy champion search in a native overlay modal.
- **Safe LCU & Live Client Data Integration**: Read-only League Client (`127.0.0.1`) discovery, editable `"Blood:"` rune page export, and public objective timers via Live Client Data (`127.0.0.1:2999`).
- **Global Install & Auto-Update**: Single-script Windows install with User `PATH`, Start Menu/Desktop shortcuts, Apps & Features registration, and scheduled HTTPS updates.

## Build, Test & Install

```powershell
# Typecheck & test
blood check
blood test

# Build & install globally to %LOCALAPPDATA%\Programs\lolalolxd
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install.ps1
```

## CLI Usage

```powershell
lolalolxd-cli.exe --version
lolalolxd-cli.exe --check-sources [champ_id] [role] [enemy_id] [tier]
lolalolxd-cli.exe --check-update
lolalolxd-cli.exe --update
lolalolxd-cli.exe --set-update-url https://your-host/manifest.json
```

## Architecture

- `package.blood` — Package manifest (`lolalolxd`)
- `src/types.blood` — Shared types and `HttpTransport` service
- `src/transport.blood` — `curl.exe` HTTP transport and mock transport
- `src/ddragon.blood` — Data Dragon client with `%LOCALAPPDATA%\lolalolxd\cache\` disk cache
- `src/stats.blood` — OP.GG patch/rank-filtered champion stats and matchup analytics
- `src/lcu.blood` — LCU credential discovery, safe rune export, and Live Client Data API
- `src/worker.blood` — Background polling and image decoding workers
- `src/render3d.blood` — Real-time 3D relic and matchup arena renderer
- `src/ui_app.blood` — Multi-window native desktop + HUD UI
- `src/updater.blood` — Automatic HTTPS updater

## Compliance

See [RIOT_COMPLIANCE.md](RIOT_COMPLIANCE.md) for the endpoint audit and Riot Games compliance details.
