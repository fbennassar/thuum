# thuum-v1 Specifications

> All four capabilities are NEW — no existing specs to delta against.

---

## game-launcher

### Purpose
Interactive game selection via fzf with detached (default) and attached (`--logs`) execution modes.

### Requirements

**GL-1: Game Selection**
The system SHALL present all game names from `~/.config/thuum/games.json` via fzf for interactive selection.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Happy path | games.json has 3+ entries | user runs `thuum` | fzf shows game names; selected game launches |
| Empty library | games.json is `[]` | user runs `thuum` | prints "No games configured", exits 1 |
| User cancels | fzf is showing games | user presses Esc | exits 0 silently |

**GL-2: Detached Launch (Default)**
The system SHALL launch the selected game as a detached background process. The terminal MUST remain usable after launch.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Default launch | game selected | no `--logs` flag | game runs in background, prompt returns immediately |
| Missing cmd | game entry has no `cmd` field | launch attempted | prints error, exits 1 |

**GL-3: Attached Launch**
The system SHALL launch the game in the foreground when `--logs` is passed, keeping stdout/stderr visible.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Logs mode | game selected | `thuum --logs` | game runs in foreground, output visible until exit |

**GL-4: Config Validation**
The system MUST validate `games.json` exists and is valid JSON before presenting selection.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Missing config | no games.json | user runs `thuum` | error with path, exit 1 |
| Invalid JSON | malformed games.json | user runs `thuum` | "Invalid JSON in games.json", exit 1 |
| Wrong permissions | games.json is 0644 | user runs `thuum` | warning printed, execution continues |

**GL-5: Trust Model**
The system SHALL document that `games.json` commands execute with user-level trust (equivalent to `~/.bashrc`). The system MUST recommend 0600 permissions on `games.json` as defense-in-depth.

---

## stats-tracking

### Purpose
Automatic playtime accumulation and last-played date per game, stored in `games.json`.

### Requirements

**ST-1: Last Played Update**
The system SHALL set `stats.last_played` (ISO 8601 date) for the launched game immediately before execution.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| First play | game has no stats object | game launched | `stats.last_played` created with current date |
| Repeat play | game has existing stats | game launched | `last_played` overwritten with current date |

**ST-2: Playtime Accumulation**
The system SHALL accumulate `stats.playtime_minutes` via an EXIT trap that computes elapsed minutes from a recorded launch timestamp. ±1 minute drift is acceptable.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Normal session | game runs 25 min | game exits normally | `playtime_minutes` incremented by 25 |
| Game crash | game crashes after 10 min | EXIT trap fires | `playtime_minutes` incremented by ~10 |
| Detached mode | game launched detached | thuum process exits | trap fires, minutes still recorded |

**ST-3: Atomic Write**
The system MUST write stats to a temp file then `mv` over `games.json` to prevent corruption.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Successful write | stats computed | jq outputs to temp | temp atomically replaces games.json |
| Write failure | disk full or jq error | write attempted | original games.json preserved, error to stderr |

---

## cli-interface

### Purpose
getopts-based argument parsing for `--logs`, `--help`, `--version` flags.

### Requirements

**CI-1: Flag Parsing**
The system SHALL parse flags via `getopts`. Supported: `-l`/`--logs`, `-h`/`--help`, `-v`/`--version`.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Help | — | `thuum --help` or `-h` | prints usage text, exits 0 |
| Version | — | `thuum --version` or `-v` | prints version string, exits 0 |
| Unknown flag | — | `thuum --foo` | prints error + usage hint, exits 1 |
| Combined | `--logs` passed | game launched | attached mode activated, no other side effects |

---

## project-packaging

### Purpose
Installer, MIT license, README quickstart, and CONTRIBUTING.md for open-source release.

### Requirements

**PP-1: Make Install**
The system SHALL provide a `make install` target that copies `thuum.sh` to `~/.local/bin/thuum` (executable) and creates `~/.config/thuum/` if absent.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Fresh install | no prior install | `make install` | binary at `~/.local/bin/thuum`, config dir exists |
| Fallback | system lacks `make` | `./install.sh` run | identical result via standalone script |

**PP-2: Uninstall**
The system SHALL provide `make uninstall` that removes the installed binary from `~/.local/bin/thuum`.

**PP-3: Documentation**
The repository MUST contain: MIT `LICENSE`, `README.md` with quickstart (install → configure → play in under 3 minutes), and `CONTRIBUTING.md` with code style and PR process.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| New user onboarding | repo cloned | follows README quickstart | installs, configures a game, launches in <3 min |
