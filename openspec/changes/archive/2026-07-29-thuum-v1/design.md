# Design: thuum v1 — Terminal Game Launcher

## Technical Approach

Refactor `thuum.sh` into a single-file bash program with a small function-based architecture. Keep the existing bash + jq + fzf stack. Add CLI flags (`--logs`, `--help`, `--version`), detached launching, automatic stats tracking, and a `make install` / `install.sh` installer. The design supports a positional game-name argument as a speed shortcut; this is not yet in the spec and should be confirmed during implementation.

## Architecture Decisions

| Decision | Options | Tradeoffs | Choice |
|---|---|---|---|
| File structure | Single file with functions; split into sourced modules | Splitting adds sourcing complexity; single file matches MVP and install simplicity | Single file with functions |
| CLI parsing | getopts only; getopts + manual long-flag normalization | getopts doesn't support long flags; manual normalization adds ~15 lines | getopts + normalize `--logs`/`--help`/`--version` to short flags before parsing |
| Direct game name | Always require fzf; allow positional argument | Bypasses fzf for speed; needs error path for unknown names | Allow positional argument; skip fzf when provided |
| Detached launch | Subshell `&` disown; `nohup` + `&` + `disown` | Subshell may still receive SIGHUP; `nohup` ignores it and keeps logs predictable | `nohup` inside a watcher subshell, redirect output to `/dev/null`, then `disown` the watcher |
| Stats in detached mode | Parent EXIT trap only; background watcher subshell | Parent trap records ~0 minutes; watcher records real session | Watcher subshell records start time, launches game, waits, writes playtime on game exit |
| Stats concurrency | Atomic `mv` only; `flock` + atomic `mv` | `flock` is not portable; atomic `mv` covers single-user use | Atomic temp-file + `mv`; accept small race window for concurrent thuum instances |
| First-run config | Create skeleton `[]`; error only | Skeleton improves UX; spec currently says error on missing | Installer creates directory and empty `[]` games.json; runtime missing config still exits 1 with path |
| Error handling | `set -euo pipefail`; no strict mode | Strict mode catches bugs; must guard expected non-zero exits | `set -euo pipefail` with explicit guards for fzf cancel, jq no-match, and `getopts` errors |

## Data Flow

```
User args → parse_args() → validate_deps() → load_config()
                                    |
                                    v
                    resolve_game() → fzf OR positional match
                                    |
                                    v
                    update_last_played(name) → atomic jq write
                                    |
                                    v
                    launch_game(name, cmd)
                      ├─ detached: spawn watcher subshell, parent exits
                      │            watcher → nohup game → wait → write_playtime()
                      └─ attached: set EXIT trap → eval cmd → trap writes playtime
```

## File Changes

| File | Action | Description |
|------|--------|-------------|
| `thuum.sh` | Modify | Refactor into functions; add CLI, detached launch, stats tracking |
| `Makefile` | Create | `install`, `uninstall`, `shellcheck` targets |
| `install.sh` | Create | Standalone installer for systems without `make` |
| `README.md` | Create | Quickstart, config format, trust model, dependency list |
| `LICENSE` | Create | MIT license |
| `CONTRIBUTING.md` | Create | Style guide, PR process, shellcheck requirement |

## Interfaces / Contracts

**Functions**:

- `parse_args()`: normalizes long flags, runs `getopts`, sets `LOGS_MODE`, `GAME_NAME`, `SHOW_HELP`, `SHOW_VERSION`.
- `validate_deps()`: checks `bash`, `jq`, `fzf` versions; exits 1 with install hint if missing.
- `load_config()`: validates `~/.config/thuum/games.json` exists and is valid JSON; warns if mode is not `0600`.
- `resolve_game()`: if `GAME_NAME` is set, match by exact name; otherwise run `fzf`; returns `GAME_CMD`.
- `update_last_played(name)`: writes current ISO date (`YYYY-MM-DD`) to `stats.last_played` atomically.
- `write_playtime(name, start_epoch)`: computes elapsed minutes, accumulates to `stats.playtime_minutes`, writes atomically.
- `launch_detached(name, cmd)`: updates `last_played`, starts watcher subshell, parent exits 0.
- `launch_attached(name, cmd)`: updates `last_played`, sets `EXIT` trap, runs `eval` foreground.

**games.json schema**:

```json
[
  {
    "name": "Minecraft",
    "cmd": "java -jar ~/minecraft.jar",
    "stats": {
      "playtime_minutes": 120,
      "last_played": "2026-07-28"
    }
  }
]
```

## Process Lifecycle

1. **Selection**: `resolve_game()` either matches the positional name or invokes `fzf`.
2. **Pre-launch write**: `update_last_played()` atomically sets `stats.last_played`.
3. **Detached path**: `launch_detached()` forks a watcher subshell that records the start epoch, runs `nohup eval "$cmd" > /dev/null 2>&1 &`, waits for the game PID, then calls `write_playtime()`. The parent disowns the watcher and exits immediately so the terminal prompt returns.
4. **Attached path**: `launch_attached()` records the start epoch, sets `trap 'write_playtime ...' EXIT`, then runs `eval "$cmd"` in the foreground. When the game exits, the `EXIT` trap fires and writes accumulated minutes.
5. **Atomic write**: `write_playtime()` uses `jq` to produce new JSON, writes to a temp file in the same directory, validates it with `jq empty`, then `mv` replaces `games.json`.

## Testing Strategy

| Layer | What to Test | Approach |
|-------|-------------|----------|
| Unit | Functions in isolation (`parse_args`, `load_config`, `update_last_played`) | `shellcheck` + manual bash sourcing with mocked inputs; no test framework yet |
| Integration | Launch dummy commands in detached and attached modes | Manual runs with a shell script that sleeps and exits |
| E2E | Fresh install, config, and launch | `install.sh` in a temporary `HOME`, run `thuum`, inspect `games.json` |

## Threat Matrix

| Boundary | Minimum adversarial cases | Applicability | Design response | Planned RED tests |
|---|---|---|---|---|
| Documentation-like paths | `requirements.txt`, executable Markdown/MDX, `README.sh` | N/A — thuum does not read or execute documentation-like paths | — | — |
| Git repository selection | `git -C`, relative paths, absolute paths | N/A — no Git repository selection in v1 | — | — |
| Commit state | staged, `commit -a`, empty index | N/A — no Git operations in v1 | — | — |
| Push state | tracking branch, first push, explicit refspec | N/A — no Git push operations in v1 | — | — |
| PR commands | explicit `--head`, environment prefix, composed commands | N/A — no PR automation in v1 | — | — |

Shell command injection risk from `eval` of `games.json` `cmd` is handled by the trust model and permission warnings in the design, not by the VCS/PR matrix above.

## Migration / Rollout

No migration required. The `stats` object is additive; entries without it receive default values on first play.

## Open Questions

- [ ] Positional game-name argument is not in the current spec; should it be added to `spec.md` before implementation?
- [ ] Should the detached mode redirect stdout/stderr to a log file under `~/.local/share/thuum/logs/` in v1.1 instead of `/dev/null`?
