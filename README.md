# thuum

Terminal game launcher with interactive fzf selection and automatic playtime
tracking. Pick a game, launch it, and thuum handles the rest — detached by
default so your terminal stays yours.

## Quickstart

```bash
# 1. Install
make install          # or: bash install.sh

# 2. Add a game to ~/.config/thuum/games.json
echo '[{"name":"Minecraft","cmd":"java -jar ~/minecraft.jar"}]' \
  > ~/.config/thuum/games.json
chmod 600 ~/.config/thuum/games.json

# 3. Launch
thuum                 # interactive fzf selector
thuum Minecraft       # launch directly by name
thuum --logs          # run attached — see game output
```

## Requirements

| Dependency | Minimum version | Purpose |
|-----------|----------------|---------|
| Bash | 5.2 | Script runtime |
| jq | 1.7 | JSON config parsing |
| fzf | 0.44 | Interactive game selection |

Install them:

```bash
# Debian/Ubuntu
sudo apt install bash jq fzf

# macOS
brew install bash jq fzf
```

## Usage

```
thuum [OPTIONS] [GAME_NAME]

Options:
  -l, --logs      Run attached — show game output in the terminal
  -h, --help      Print this help message and exit
  -v, --version   Print version information and exit
```

### Detached mode (default)

The game launches in the background. Your terminal prompt returns immediately.
When the game exits, playtime is accumulated automatically via a background
watcher. No output is shown — use `--logs` if you need to see it.

### Attached mode (`--logs`)

The game runs in the foreground. stdout and stderr are visible. Playtime is
tracked when the process exits (via EXIT trap). This covers both normal exit
and crashes (Ctrl-C).

### Playtime tracking

thuum tracks two stats per game in `games.json`:

- `stats.last_played` — ISO 8601 date (updated before each launch).
- `stats.playtime_minutes` — accumulated minutes across all sessions.

Stats are written atomically (temp file → mv). ±1 minute drift is expected.

## Configuration

The config file lives at `~/.config/thuum/games.json`. It's a JSON array of
game objects:

```json
[
  {
    "name": "Minecraft",
    "cmd": "java -jar ~/minecraft.jar",
    "stats": {
      "playtime_minutes": 120,
      "last_played": "2026-07-28"
    }
  },
  {
    "name": "Doom",
    "cmd": "gzdoom -iwad ~/doom/DOOM.WAD"
  }
]
```

- `name` — required, unique identifier shown in fzf.
- `cmd` — required, the shell command to launch the game.
- `stats` — optional, auto-populated by thuum on first play.

## Trust Model

**`games.json` commands execute with user-level trust** — equivalent to
commands in `~/.bashrc`. Only add games you trust.

**Defense-in-depth**: Keep `games.json` at `0600` permissions
(`chmod 600 ~/.config/thuum/games.json`). This prevents other users on the
system from injecting commands into your config. thuum warns if permissions
are looser than `0600`.

## Installer

```bash
# Makefile (recommended)
make install        # → ~/.local/bin/thuum + ~/.config/thuum/
make uninstall      # → removes binary only (config preserved)
make shellcheck     # → lint thuum.sh

# Standalone script (no make required)
bash install.sh     # → same result as make install
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for code style, PR process, and shellcheck
requirements.

## License

MIT — see [LICENSE](LICENSE).
