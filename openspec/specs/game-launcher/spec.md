# game-launcher — thuum

## Purpose
Interactive game selection via fzf with detached (default) and attached (`--logs`) execution modes.

## Requirements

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
