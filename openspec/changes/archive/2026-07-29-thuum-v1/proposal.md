# Proposal: thuum v1 — From MVP to Open-Source Game Launcher

## Intent

thuum is a terminal-native game launcher written in Bash. The current 29-line MVP works but blocks the terminal, has no error handling, no stats, no installer, and no documentation. v1 transforms it into a release-ready open-source tool: games launch detached by default, stats are tracked automatically, and anyone can install it with one command.

**Problem**: Terminal users who launch games from CLI lose their terminal to the game process. There's no lightweight, bash-native launcher that respects the terminal workflow.

**Audience**: Terminal-native users (speed, keyboard-driven) and open-source enthusiasts (extensibility, hackable config).

## Scope

### In Scope
- **Detached launching by default**: Games launch in background via `nohup`/`disown` pattern; terminal stays usable
- **`--logs` / `-l` flag**: Optional attached mode to keep stdout/stderr visible for debugging
- **Stats tracking**: Accumulated playtime (hours:minutes) and last played date per game, stored in `games.json`
- **Installer**: `make install` target + `install.sh` fallback; copies binary to `~/.local/bin/`, config to `~/.config/thuum/`
- **Open-source packaging**: MIT license, README with quickstart, CONTRIBUTING.md
- **CLI argument parsing**: `getopts`-based flag handling (`--logs`, `--help`, `--version`)
- **Config validation**: Verify `games.json` exists, is valid JSON, and has correct ownership/permissions (0600)

### Out of Scope
- Cover art / carátulas (explored, viable with chafa — deferred to v1.1)
- Date added to library (deferred to stats expansion)
- Session counter (deferred)
- Shell completions (bash/zsh/fish)
- Man page
- Test framework integration (bats/shellspec)

## Capabilities

> Contract between proposal and specs phases. `openspec/specs/` is currently empty — all capabilities are new.

### New Capabilities
- `game-launcher`: Interactive game selection via fzf with detached (default) and attached (`--logs`) execution modes
- `stats-tracking`: Automatic playtime accumulation and last-played date updates per game entry in `games.json`
- `cli-interface`: getopts-based argument parsing for `--logs`, `--help`, `--version` flags
- `project-packaging`: Installer (`make install` / `install.sh`), MIT license, README quickstart, CONTRIBUTING.md

### Modified Capabilities
None — no existing specs.

## Approach

**Pure Bash Evolution** (recommended by exploration). Single-file `thuum.sh` refactored into well-structured functions:

1. **Argument parsing**: `getopts` loop at script entry, sets `LOGS_MODE`, `SHOW_HELP`, `SHOW_VERSION` flags
2. **Config validation**: Function checks file existence, JSON validity (`jq empty`), permissions
3. **Game selection**: fzf with `--prompt`, `--layout=reverse`, `--border=rounded` (preserved from MVP)
4. **Stats update**: Before launch, use `jq` to update `last_played` (ISO date) and increment `playtime_minutes` based on session tracking
5. **Launch**: Default path uses `( eval "$CMD" & ) disown` for detached; `--logs` path uses foreground `eval "$CMD"`
6. **Playtime tracking**: Record launch timestamp, trap EXIT to calculate elapsed minutes and write back via `jq`

Dependencies remain minimal: `bash >= 5.0`, `jq >= 1.6`, `fzf >= 0.30`.

## Affected Areas

| Area | Impact | Description |
|------|--------|-------------|
| `thuum.sh` | Modified | Full restructure: functions, getopts, detached launch, stats tracking |
| `Makefile` | New | Install, uninstall, shellcheck, lint targets |
| `install.sh` | New | Standalone installer for systems without make |
| `README.md` | New | Quickstart, install instructions, config format, contribution guide |
| `LICENSE` | New | MIT license |
| `CONTRIBUTING.md` | New | How to contribute, code style, PR process |
| `~/.config/thuum/games.json` | Modified | Schema extended with `stats.playtime_minutes` and `stats.last_played` per game |

## Risks

| Risk | Likelihood | Mitigation |
|------|------------|------------|
| `eval` executes untrusted commands | Med | Document trust model (config = ~/.bashrc level), validate file permissions 0600, add shellcheck to CI |
| Playtime tracking inaccurate if game crashes | Med | Use EXIT trap with timestamp diff; accept ±1 minute drift as acceptable for v1 |
| `jq` write-back corrupts games.json | Low | Write to temp file first, then `mv` (atomic replace); validate JSON before overwriting |
| fzf version incompatibility | Low | Document minimum fzf version; graceful degradation if flags unsupported |
| Scope creep into cover art | Med | Explicitly deferred; reject PRs adding chafa/image deps before v1 ships |

## Rollback Plan

1. `thuum.sh` is a single file — `git checkout` restores any previous version
2. `games.json` stats fields are additive; removing them doesn't break the launcher
3. `make uninstall` removes installed binary and man page (if added later)
4. No database migrations or state that can't be reversed

## Dependencies

- `bash >= 5.0` (associative arrays, `mapfile`)
- `jq >= 1.6` (JSON read/write)
- `fzf >= 0.30` (interactive selection)
- `make` (for `make install`; `install.sh` as fallback)

## Success Criteria

- [ ] `thuum` launches a selected game in background; terminal prompt returns immediately
- [ ] `thuum --logs` launches a game in foreground; stdout/stderr visible until game exits
- [ ] After a game session, `games.json` reflects updated `playtime_minutes` and `last_played`
- [ ] `make install` places `thuum` in `~/.local/bin/` and creates default config directory
- [ ] README allows a new user to install, configure, and launch a game in under 3 minutes
- [ ] `shellcheck thuum.sh` passes with zero warnings
- [ ] MIT license and CONTRIBUTING.md present in repository root

## Testability Impact

No test framework installed for v1. Code structured as functions to enable future bats/shellspec adoption. shellcheck added as minimum quality gate.
