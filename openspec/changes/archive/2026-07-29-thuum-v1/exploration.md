# Exploration: thuum v1 — From MVP to Open-Source Game Launcher

## Current State

**thuum.sh** is a 29-line Bash script that reads a JSON game list from `~/.config/thuum/games.json`, pipes game names into `fzf` for interactive selection, and uses `eval` on the selected game's `cmd` field. No backgrounding, no logging, no tests, no docs.

### Current Weaknesses
1. **`eval "$COMANDO"`** — Untrusted command execution vector. Any game entry with shell metacharacters or injection payloads executes unfiltered. For a personal tool this is acceptable; for open-source distribution it's a liability.
2. **Synchronous blocking** — The script replaces its process (`exec`-equivalent via `eval`) and blocks the terminal until the game exits.
3. **No error handling** — Failed jq parsing, missing fields, or malformed JSON produce hard-to-debug errors.
4. **No tests** — Zero test coverage, no CI.
5. **No documentation** — No README, license, contribution guide, or install instructions.
6. **Hardcoded config path** — No `--config` flag override.

## Affected Areas

| File | Role | Impact |
|------|------|--------|
| `thuum.sh` | Entry point — current MVP | Full rewrite/restructure |
| `~/.config/thuum/games.json` | Game definitions (manual JSON) | Schema extension for stats, cover art paths |
| `~/.config/thuum/stats.json` | Does not exist yet | New — optional game stats file |
| `openspec/changes/thuum-v1/` | SDD change artifacts | Created this session |

## Approaches

### 1. Pure Bash Evolution (Recommended)

Refactor thuum.sh into a well-structured single-file tool with embedded functions, `getopts` argument parsing, and optional background launching.

- **Pros**: No new runtime dependencies beyond the current bash+jq+fzf stack; simplest evolution path; preserves the one-file-deploy ethos
- **Cons**: Bash module system is non-existent (source+functions only); scaling beyond ~300 lines becomes unwieldy
- **Effort**: Medium

### 2. Two-File Modular Layout

Split into `thuum` (main CLI entry) and `lib/thuum-lib.sh` (sourced functions). Install both under `/usr/local/lib/thuum/`.

- **Pros**: Clear separation of concerns; reusable library for potential GUI or TUI wrappers; follows established patterns (e.g., `git`, `docker`)
- **Cons**: Requires source-path management; install script more complex; over-engineered for thuum's current scope
- **Effort**: Medium-High

### 3. Rewrite in Go / Rust

Full rewrite in a compiled language with native terminal handling.

- **Pros**: Type safety, test framework built-in, cross-compilation, no eval risk, proper background process management
- **Cons**: Abandons existing MVP entirely; adds build toolchain requirement; contradicts the project's bash-native identity
- **Effort**: Very High (not recommended for v1)

## Detailed Findings

### A. Detached Launching — Options

| Technique | Signal Safe | Logs Visible | Notes |
|-----------|-------------|--------------|-------|
| `cmd &` | No (SIGHUP) | Mixed | Simplest; killed on shell exit |
| `nohup cmd &` | Yes | Writes to nohup.out | Standard UNIX; disconnects from terminal |
| `(cmd &) && disown` | Yes | No | Best for full detachment; shell won't wait or reap |
| `setsid cmd` | Yes (double-fork) | Inherits /dev/null | Full daemonization; over-engineered for games |
| `cmd &` with `trap '' HUP` | Yes | Terminal mixed | Keeps stdout visible; risk of accidental input |

**Recommendation**: Use `( "$CMD" & ) 2>/dev/null; disown` for default (headless) mode. Add `-l`/`--logs` flag that changes to `"$CMD"` (foreground, no backgrounding) so output streams to terminal.

### B. eval Security — Mitigation

`eval` is required because game commands can contain shell syntax (`java -jar ~/Games/...`, relative paths with `./`, compound commands). Options:

1. **Keep eval but sandbox**: Validate config file ownership (must be user-owned, mode 0600). Add shellcheck-pedantic quoting. Document that `games.json` is equivalent to a `~/.bashrc` — same trust model.
2. **Replace with array-based execution**: Parse `cmd` into an array with `read -ra` to avoid shell interpretation. **Fails** for compound commands or env var expansions.
3. **Sourced config instead of JSON**: Use a Bash config file with functions instead of JSON+eval. More native but loses the declarative JSON appeal.

**Recommendation**: Keep `eval` for v1 but (a) document the security model explicitly, (b) validate config file ownership/permissions, (c) add `shellcheck` to CI.

### C. Terminal Image Support

**Environment**: Terminal is `kitty` (TERM=xterm-kitty). Both `kitty` (icat) and `chafa` (v1.14.0) and `convert` (ImageMagick 6.9.12) are installed.

| Protocol | Status | thuum Viability |
|----------|--------|-----------------|
| **Kitty terminal protocol** | Available: `kitty +kitten icat` OR direct escape sequences | High — precise, fast, native to user's terminal; but kitty-only |
| **Chafa output** | Available: `chafa --format=kitty` or `chafa --format=symbols` (ASCII) | High — cross-terminal fallback with `symbols` mode |
| **Sixel** | Not detected in terminfo; uncommon in modern terminals | Low |
| **iTerm2** | macOS-only | Not applicable |
| **ASCII art (chafa symbols)** | `chafa --format=symbols --symbols all` | Universal — works in any terminal |

**Recommendation for v1**: Ship ASCII art cover rendering via `chafa --format=symbols` as the default (zero-config, works everywhere). Detect kitty protocol at runtime and optionally switch to high-quality output. Use in fzf `--preview` window.

**Implementation pattern for fzf preview**:
```bash
fzf --preview 'test -f "$THUUM_COVERS/${1}.png" && chafa \
  --format=symbols --symbols all --size=30x20 \
  "$THUUM_COVERS/${1}.png" || echo "No cover art"'
```

### D. Game Stats Schema

#### Option A: Embedded in games.json
```json
{
  "name": "Mindustry",
  "cmd": "./Games/mindustry-64-bit/Mindustry",
  "cover": "~/.config/thuum/covers/Mindustry.png",
  "stats": {
    "playtime_minutes": 145,
    "last_played": "2026-07-27T21:30:00Z",
    "date_added": "2026-04-03T15:27:00Z",
    "launch_count": 12
  }
}
```
- **Pros**: Single file, atomic saves
- **Cons**: Stats intermingled with config; file becomes write-heavy; harder to diff/merge

#### Option B: Separate stats.json
```json
{
  "Mindustry": {
    "playtime_minutes": 145,
    "last_played": "2026-07-27T21:30:00Z",
    "date_added": "2026-04-03T15:27:00Z",
    "launch_count": 12
  }
}
```
- **Pros**: Clean separation of concerns; config stays declarative; stats can be gitignored independently
- **Cons**: Two files to manage; stats may drift from config

**Recommendation for v1**: Use Option A (embedded stats) for simplicity. Track `date_added` as required (set at game creation), `last_played` and `launch_count` as auto-updated, `playtime_minutes` as manual or future automatic. Option B can be a v2 migration when stats tracking becomes more sophisticated.

### E. Open-Source Project Structure

```
thuum/
├── thuum.sh          # Main script (executable)
├── README.md         # Install, usage, configuration
├── LICENSE           # MIT (recommended for maximum adoption)
├── CONTRIBUTING.md   # PR guidelines, code style
├── Makefile          # install, uninstall, shellcheck targets
├── install.sh        # Cross-platform install (or Makefile handles this)
├── man/thuum.1       # Man page (optional for v1)
├── completions/
│   └── thuum.bash    # Bash completion (optional for v1)
└── tests/            # Shell test suite (bats or similar)
    └── test_thuum.sh
```

**Recommendation**: Start minimal — `thuum.sh`, `README.md`, `LICENSE`, and a `Makefile` with `install`/`shellcheck` targets. Add `CONTRIBUTING.md`, man page, and completion scripts as the project gains traction.

### F. fzf Customization Potential

fzf already offers everything thuum needs for an interactive launcher:

- **`--preview`**: Show game details, cover art (via chafa), or file info
- **`--preview-window`**: Position/size control for the preview pane
- **`--bind`**: Custom keybindings (e.g., `ctrl-e` to edit config, `ctrl-d` to delete game)
- **`--color`**: Custom color schemes via `--color` or `FZF_DEFAULT_OPTS`
- **`--header`**: Show persistent header with instructions/keybindings
- **`--expect`**: Capture specific keys for custom actions

fzf is essentially thuum's "UI framework" — it handles keyboard navigation, filtering, and display. The main script's job is to pipe well-structured input and handle the selected output.

### G. Shellcheck & Testing

- **shellcheck**: Not currently installed. Should be added as a CI dependency and `make lint` target.
- **Testing**: No shell testing framework installed. Options ranked by ecosystem fit:
  1. **bats** (most popular): `bats tests/` — clear TAP output, CI-friendly. Not installed.
  2. **shellspec** (more expressive): RSpec-like DSL for shell. Not installed.
  3. **shunit2** (xUnit style): Older, simpler. Not installed.
- **Recommendation for v1**: Add `shellcheck` to CI. Skip test framework for v1 (the tool is too small to justify the overhead), but structure code to be testable when tests are added later.

### H. Dependency Requirements

| Tool | Status | Needed For | Can Be Optional? |
|------|--------|------------|------------------|
| `bash` (≥4.0) | ✓ 5.2.21 | Core runtime | No |
| `jq` (≥1.6) | ✓ 1.7 | JSON parsing | No |
| `fzf` (≥0.44) | ✓ 0.44.1 | Interactive selection | No — core UX |
| `chafa` (≥1.10) | ✓ 1.14.0 | Cover art rendering | Yes — gracefully degrade |
| `shellcheck` | ✗ Not installed | CI linting | Yes — dev-only |
| ImageMagick (`convert`) | ✓ 6.9.12 | Cover art conversion/resize | Yes — chafa handles input natively |

## Recommendation

**Start with Approach 1 (Pure Bash Evolution)**. It's the smallest lift, preserves the existing one-file-deploy model, and doesn't introduce any new runtime dependencies. The v1 should focus on:

1. **Argument parsing** via `getopts`: `-l`/`--logs` (foreground), `-c`/`--config` (custom path), `-h`/`--help`
2. **Detached launching**: `( "$CMD" & ) 2>/dev/null; disown` as default; `-l` keeps foreground
3. **Security**: Validate config file permissions; document eval trust model; add `shellcheck` to CI
4. **JSON schema**: Add `cover` (optional path), `date_added`, `last_played`, `launch_count` to games.json
5. **fzf refinement**: Preview window showing game metadata; optional cover art via `chafa`
6. **Open-source packaging**: README, LICENSE (MIT), Makefile with `install`/`shellcheck`/`uninstall`
7. **Cover art**: Ship ASCII-only (chafa symbols) as default; detect kitty protocol for high-quality; make it opt-in per-game via the `cover` field

## Risks

1. **eval is non-negotiable in bash for this use case**. The only way to remove it is to restrict `cmd` to simple executables without arguments/shell expansions — which breaks existing configs and limits expressiveness. Mitigation: document the trust model clearly, validate file permissions, add `shellcheck`.
2. **Terminal portability for cover art**. chafa symbols mode works universally but is lower quality. Kitty protocol is high-quality but only works in Kitty. Mitigation: detect terminal capabilities at runtime; fall back gracefully.
3. **JSON stats management in bash**. Writing JSON from bash (without a proper JSON library) is error-prone — manual string escaping, no schema validation. Mitigation: use `jq` for both read and write (`jq --arg ...` to update fields); keep stats mutation minimal.
4. **fzf version availability**. fzf 0.44 is modern with excellent preview features, but some distros ship older versions. Mitigation: test feature detection or minimum version check.
5. **Scope creep**. The v1 wishlist spans fundamental architecture, open-source polish, terminal graphics research, and stats tracking. Risk of trying to do too much. Mitigation: prioritize strictly for v1; push cover art and stats to v1.1 if complexity grows.

## Ready for Proposal

**Yes** — the exploration is complete. The orchestrator should proceed to `sdd-design` or `sdd-spec` after proposal. Key topics for the proposal:

- **Schema decisions**: embedded vs separate stats; cover art path convention
- **Delivery strategy**: single PR vs chained (expected <400 lines for the bash script changes, but the cover art + stats research may push it; recommend `ask-on-risk`)
- **Phase order**: Proposal → Design → Spec → Tasks → Apply (cover art is a design question, stats is a spec question — design first clarifies both)
