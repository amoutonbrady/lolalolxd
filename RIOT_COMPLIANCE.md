# Riot Games Compliance Audit

`lolalolxd` is designed to comply with Riot Games' Third-Party Developer Policies and League of Legends Terms of Service. Every local and remote endpoint used by the application is listed and audited below.

## Summary Guarantees

| Policy Area | Status | Details |
|---|---|---|
| DLL injection | **None** | Never injects code into `League of Legends.exe` or `LeagueClientUx.exe`. |
| Game memory reading | **None** | Never opens game process memory (`ReadProcessMemory` is never used). |
| DirectX / Vulkan hooks | **None** | HUD is a separate native OS window (`ui.app.WindowKind.OverlayHud`), not an injected graphics hook. |
| Input automation / scripting | **None** | Never sends simulated keyboard/mouse inputs or automates gameplay/queues/bans/picks. |
| Hidden enemy cooldowns or unseen timers | **None** | Never tracks enemy summoner spell cooldowns, ward timers, or fog-of-war events. Objective timers derive solely from public `eventdata` (`DragonKill` +300s, `BaronKill` +360s). |
| TLS verification for public HTTPS | **Enforced** | `LiveCurl` only permits `-k` (skip self-signed cert check) when `insecure_local == true` **and** the URL explicitly targets `127.0.0.1` or `localhost`. |
| Safe rune page management | **Enforced** | Only creates or updates **editable** pages (`is_editable == true`), preferring pages named `"Blood:*"`. Never modifies or deletes Riot preset pages (`is_editable == false`). |

## Remote Endpoints

All remote requests use verified HTTPS (standard system CA trust store via `C:\Windows\System32\curl.exe`).

| Host / Endpoint | Purpose | Data Accessed |
|---|---|---|
| `GET https://ddragon.leagueoflegends.com/api/versions.json` | Detect latest live patch | Public patch version strings |
| `GET https://ddragon.leagueoflegends.com/cdn/{patch}/data/en_US/champion.json` | Static champion catalog | Public champion IDs, keys, names, titles |
| `GET https://ddragon.leagueoflegends.com/cdn/{patch}/data/en_US/runesReforged.json` | Static rune tree catalog | Public rune tree and perk metadata |
| `GET https://ddragon.leagueoflegends.com/cdn/{patch}/data/en_US/item.json` | Static item catalog | Public item IDs and names |
| `GET https://ddragon.leagueoflegends.com/cdn/{patch}/img/{champion,item,spell}/*.png` & `/cdn/img/perk-images/*.png` | Static game artwork (cached on disk per patch) | Public champion portraits, item, spell, and rune icons |
| `GET https://ddragon.leagueoflegends.com/cdn/img/champion/splash/{key}_0.jpg` | Champion splash art (cached on disk per patch) | Public full-resolution champion splash artwork |
| `GET https://lol-api-champion.op.gg/api/global/champions/ranked?tier={tier}` | Current-patch global tier list | Public aggregate champion tier/rank/win/pick/ban rates |
| `GET <user-configured HTTPS update URL>` (optional) | Automatic app update check & binary download | Public release manifest, SHA-256 checksum, and binary (HTTPS enforced, never `-k`, zero telemetry) |
| `GET https://lol-api-champion.op.gg/api/global/champions/ranked/{champ_id}/{role}?tier={tier}` | Aggregate champion stats & builds | Public win/pick/ban rates, runes, spells, items, skills |
| `GET https://lol-api-champion.op.gg/api/global/champions/ranked/{champ_id}/{role}/counters?tier={tier}` | Matchup counter list | Public aggregate matchup win rates |
| `GET https://lol-api-champion.op.gg/api/global/champions/ranked/{champ_id}/{role}/counters/{enemy_id}?tier={tier}` | Head-to-head matchup analytics | Public lane/damage/objective aggregate stats |

No Riot developer API keys are embedded in this repository, and no user telemetry or credentials are transmitted to any remote server.

## Local Riot Client (LCU) Endpoints

Accessed exclusively on `https://127.0.0.1:<port>` using HTTP Basic auth (`riot:<lockfile_password>`) discovered locally from the Riot lockfile (`%LOL_LOCKFILE%`, `C:\Riot Games\League of Legends\lockfile`, `D:\Riot Games\League of Legends\lockfile`) or read-only `Get-CimInstance Win32_Process` inspection of `LeagueClientUx.exe`. The LCU password is never logged, cached to disk, or sent off-machine.

| Method & Path | Purpose | Read / Write |
|---|---|---|
| `GET /lol-summoner/v1/current-summoner` | Display connected Riot ID / summoner name in header | Read-only |
| `GET /lol-gameflow/v1/gameflow-phase` | Show client phase (`None`, `Lobby`, `ChampSelect`, `InProgress`, etc.) | Read-only |
| `GET /lol-gameflow/v1/session` | Read active match roster (team, champion ID, position, PUUID) for live scouting | Read-only |
| `GET /lol-ranked/v1/ranked-stats/{puuid}` | Display player rank tier, division, and LP in Live Match view | Read-only |
| `GET /lol-match-history/v1/products/lol/{puuid}/matches` | Compute recent average KDA and win rate in Live Match view | Read-only |
| `GET /lol-champ-select/v1/session` | Detect player's assigned role, pick/intent, and lobby state | Read-only |
| `GET /lol-perks/v1/recommended-pages/champion/{champ_id}/position/{pos}/map/11` | Fallback rune recommendation when remote stats are unavailable | Read-only |
| `GET /lol-perks/v1/pages` | List rune pages to find editable `"Blood:"` page or free slot | Read-only |
| `POST /lol-perks/v1/pages` | Create a new user-requested/auto-export rune page | Write (user-controlled) |
| `PUT /lol-perks/v1/pages/{id}` | Update an existing **editable** page (`is_editable == true`) | Write (editable only) |
| `DELETE /lol-perks/v1/pages/{id}` | Fallback before `POST` only for an existing **editable** page when `PUT` fails | Write (editable only) |

## Live Client Data API (`127.0.0.1:2999`)

Riot's officially supported local read-only endpoint for active games. Accessed exclusively on `https://127.0.0.1:2999` with no authentication.

| Method & Path | Purpose |
|---|---|
| `GET /liveclientdata/gamestats` | Public game clock and game mode |
| `GET /liveclientdata/activeplayer` | Local player name, champion, and current gold |
| `GET /liveclientdata/playerlist` | Public scoreboard (champion names, levels, KDA, CS, ward score, items, runes, summoner spells, team, respawn timer) |
| `GET /liveclientdata/eventdata` | Public game events used to compute Dragon (+300s) and Baron (+360s) respawn timers |

## Matchup Overlay Keybind

The Porofessor-style 5v5 Matchup Overlay is toggled using read-only Win32 `GetAsyncKeyState` polling (default `Ctrl+X`, configurable to `Alt+X`, `Ctrl+Shift+X`, or `F9`, scoped to active matches by default). It uses zero keyboard hooks, never steals or injects inputs, never inspects game memory, and only displays read-only public data from `/liveclientdata` and the local League Client (LCU).

## Rune Export Safety

When exporting a rune page (`src/lcu.blood`):

1. Fetches `GET /lol-perks/v1/pages`.
2. Prefers updating an existing editable page (`is_editable == true`) whose name starts with `"Blood:"` via `PUT /lol-perks/v1/pages/{id}` (falling back to `DELETE` + `POST` if `PUT` returns HTTP ≥ 400).
3. Otherwise creates a new page via `POST /lol-perks/v1/pages`.
4. If the client rejects creation (e.g., max rune page slots reached), replaces only the active editable page—or last editable page—and **never** modifies or deletes Riot preset pages (`is_editable == false`).
5. Deduplicates automatic exports via `ExportDeduper` so the same `(champion, role, tier, rune build)` is not repeatedly rewritten.
