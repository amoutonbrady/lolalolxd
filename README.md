<p align="center">
  <img src="assets/hero-banner.png" alt="lolalolxd — Pure Blood League of Legends Companion" width="100%" />
</p>

<h1 align="center">lolalolxd</h1>

<p align="center">
  <strong>A 100% pure Blood native Windows companion &amp; live HUD overlay for League of Legends.</strong><br/>
  Zero HTML/JS/CSS. Zero Electron or WebView2. Zero DirectX hooks.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/built%20with-Blood-8B1E2D?style=flat-square" alt="Built with Blood" />
  <img src="https://img.shields.io/badge/platform-Windows-0078D4?style=flat-square" alt="Windows" />
  <img src="https://img.shields.io/badge/binary-4.37%20MB-C9A45C?style=flat-square" alt="Binary size 4.37 MB" />
  <img src="https://img.shields.io/badge/release%20build-1.73%20s-22D3EE?style=flat-square" alt="Release compile time 1.73 s" />
  <img src="https://img.shields.io/badge/Riot%20ToS-compliant-10B981?style=flat-square" alt="Riot ToS compliant" />
</p>

---

## Performance

Built natively with Blood first-party packages (`ui`, `ui.app`, `image`, `math`) and zero browser runtime:

| Metric | Value | Notes |
|---|---|---|
| **Binary size** | **4.37 MB** (`4,584,960 bytes`) | Single self-contained native Windows `.exe` (embedded icon + `VERSIONINFO`) |
| **Compile time** | **1.73 s** | `blood build --release` incremental release build on Windows |
| **Peak RAM** | *TBD (not yet benchmarked in-game)* | Native D3D12 UI with zero Chromium/Electron/Node.js overhead |
| **UI frame budget** | **60+ FPS** | All HTTP, OP.GG, Data Dragon, LCU polling, and image decoding run on background OS threads |

## Features

- **Pure Blood Real-Time 3D & Motion**: Rotating 3D octahedron relic with counter-rotating gyroscopic rings, a 3D matchup duel arena inside the Win Rate arc gauge, animated Bezier rune conduits, and spring-physics transitions.
- **Translucent Overlay HUD (`WinId.Hud`)**: Separate click-through DirectComposition window with configurable opacity, anchor position, live KP%, recall readiness, CS/level diff, and objective alerts — zero DirectX hooks.
- **Live Artwork & Typography**: Pure-Blood JPEG/PNG decoding for Riot Champion splash art, portraits, items, spells, runes, and native Windows **Segoe UI** / **Cascadia Mono** typography with integer pixel sizing for sharp DirectWrite rendering.
- **Instant `Ctrl+K` Command Palette**: Fuzzy champion search in a native overlay modal.
- **Non-Blocking Dual-Worker Architecture**: Background OS threads handle Data Dragon, OP.GG, and LCU polling plus image decoding so tab switches and 3D motion never stutter.
- **Safe LCU & Live Client Data Integration**: Read-only League Client (`127.0.0.1`) discovery, editable `"Blood:"` rune page export, and public objective timers via Live Client Data (`127.0.0.1:2999`).
- **Global Install & Auto-Update**: Single-script Windows install with User `PATH`, Start Menu/Desktop shortcuts, Apps & Features registration, and scheduled HTTPS updates.

## Install (Windows)

Run this one-liner in PowerShell to download the latest release, install to `%LOCALAPPDATA%\Programs\lolalolxd`, add shortcuts & User `PATH`, and enable automatic updates:

```powershell
irm https://raw.githubusercontent.com/amoutonbrady/lolalolxd/main/scripts/web-install.ps1 | iex
```

## Build from Source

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
