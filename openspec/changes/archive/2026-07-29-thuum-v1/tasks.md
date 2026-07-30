# Tasks: thuum v1 — Terminal Game Launcher

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | 400–500 |
| 800-line budget risk | Low |
| Chained PRs recommended | No |
| Suggested split | Single PR |
| Delivery strategy | ask-on-risk |
| Chain strategy | pending |

Decision needed before apply: Yes
Chained PRs recommended: No
Chain strategy: pending
800-line budget risk: Low

## Phase 1: Foundation — CLI Parsing & Config

- [x] 1.1 Refactor `thuum.sh`: add `set -euo pipefail`, function skeleton, help/version text constants
- [x] 1.2 Add `parse_args()`: normalize `--logs`/`--help`/`--version` to short flags via getopts; capture positional game name as `GAME_NAME`
- [x] 1.3 Add `validate_deps()`: check bash, jq, fzf are present; exit 1 with install hint for missing deps
- [x] 1.4 Add `load_config()`: validate `~/.config/thuum/games.json` exists, valid JSON via `jq empty`, mode warning if not 0600

## Phase 2: Core — Selection, Launch & Stats

- [x] 2.1 Add `resolve_game()`: if `GAME_NAME` set, exact-match by name; else invoke fzf; handle empty/cancel/missing
- [x] 2.2 Add `update_last_played(name)`: write ISO date to `stats.last_played` via jq to temp file + atomic mv
- [x] 2.3 Add `write_playtime(name, start_epoch)`: compute Δ minutes, accumulate to `stats.playtime_minutes`, atomic write (jq → temp → mv), validate JSON before replace
- [x] 2.4 Add `launch_detached(name, cmd)`: spawn watcher subshell (record epoch → nohup → wait → write_playtime), disown watcher, parent exits 0
- [x] 2.5 Add `launch_attached(name, cmd)`: record epoch, set `trap write_playtime EXIT`, eval cmd in foreground
- [x] 2.6 Wire `main()`: parse_args → validate_deps → load_config → resolve_game → update_last_played → launch (detached or attached by LOGS_MODE)

## Phase 3: Packaging — Installer

- [x] 3.1 Create `Makefile` with `install` (cp thuum.sh → ~/.local/bin/thuum, chmod +x, mkdir -p ~/.config/thuum), `uninstall` (rm binary), `shellcheck` target
- [x] 3.2 Create `install.sh`: standalone installer replicating make install; create config dir + skeleton `games.json` (`[]`)

## Phase 4: Documentation

- [x] 4.1 Create `LICENSE` — MIT license text
- [x] 4.2 Create `CONTRIBUTING.md` — code style, PR process, shellcheck requirement
- [x] 4.3 Create `README.md` — quickstart (install → configure → play in <3 min), config format, trust model, dependency versions
