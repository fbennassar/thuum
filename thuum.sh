#!/bin/bash
# thuum — terminal game launcher with playtime tracking
# Dependencies: bash 5.2+, jq 1.7+, fzf 0.44+
set -euo pipefail

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------
readonly VERSION="1.0.0"
readonly CONFIG_FILE="$HOME/.config/thuum/games.json"
readonly CONFIG_DIR="$(dirname "$CONFIG_FILE")"

readonly HELP_TEXT="Usage: thuum [OPTIONS] [GAME_NAME]

Terminal game launcher with interactive selection and playtime tracking.

Options:
  -l, --logs      Run attached — show game output in the terminal
  -h, --help      Print this help message and exit
  -v, --version   Print version information and exit

If GAME_NAME is provided, it is launched directly (exact name match).
Otherwise, thuum opens an interactive fzf selector with all configured games.

Config:  $CONFIG_FILE
Docs:    https://github.com/fbennassar/thuum"

# ---------------------------------------------------------------------------
# Global state (set by parse_args / resolve_game)
# ---------------------------------------------------------------------------
LOGS_MODE=false
GAME_NAME=""
SELECTED_NAME=""
GAME_CMD=""

# ---------------------------------------------------------------------------
# parse_args — normalise long flags and run getopts
# ---------------------------------------------------------------------------
parse_args() {
    local args=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --logs)    args+=("-l") ;;
            --help)    args+=("-h") ;;
            --version) args+=("-v") ;;
            --*)
                echo "thuum: unknown option: $1" >&2
                echo "Try 'thuum --help' for usage." >&2
                exit 1
                ;;
            *) args+=("$1") ;;
        esac
        shift
    done
    set -- "${args[@]}"

    while getopts "lhv" opt; do
        case "$opt" in
            l) LOGS_MODE=true ;;
            h) echo "$HELP_TEXT"; exit 0 ;;
            v) echo "thuum v$VERSION"; exit 0 ;;
            *) echo "Try 'thuum --help' for usage." >&2; exit 1 ;;
        esac
    done
    shift $((OPTIND - 1))

    # Remaining positional argument is the game name (speed shortcut)
    if [[ $# -gt 0 ]]; then
        GAME_NAME="$1"
    fi
}

# ---------------------------------------------------------------------------
# validate_deps — ensure bash, jq, fzf are installed
# ---------------------------------------------------------------------------
validate_deps() {
    local missing=()
    for dep in bash jq fzf; do
        if ! command -v "$dep" >/dev/null 2>&1; then
            missing+=("$dep")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "thuum: missing dependencies: ${missing[*]}" >&2
        echo "Install them with your package manager and try again." >&2
        echo "  Debian/Ubuntu:  sudo apt install ${missing[*]}" >&2
        echo "  macOS (Homebrew): brew install ${missing[*]}" >&2
        exit 1
    fi
}

# ---------------------------------------------------------------------------
# load_config — validate games.json exists, is valid JSON, has safe perms
# ---------------------------------------------------------------------------
load_config() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "thuum: config file not found at $CONFIG_FILE" >&2
        echo "Create it with: echo '[]' > $CONFIG_FILE" >&2
        echo "Or run: thuum install" >&2
        exit 1
    fi

    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        echo "thuum: invalid JSON in $CONFIG_FILE" >&2
        exit 1
    fi

    # Permission warning — defense-in-depth for a file that contains
    # executable commands with user-level trust.
    local perms
    if stat -c "%a" "$CONFIG_FILE" >/dev/null 2>&1; then
        perms=$(stat -c "%a" "$CONFIG_FILE")
    else
        perms=$(stat -f "%Lp" "$CONFIG_FILE" 2>/dev/null || echo "???")
    fi

    if [[ "$perms" != "600" ]]; then
        echo "thuum: warning — $CONFIG_FILE has permissions $perms." >&2
        echo "        chmod 600 $CONFIG_FILE is recommended (defense-in-depth)." >&2
    fi
}

# ---------------------------------------------------------------------------
# resolve_game — interactively select or match by GAME_NAME
# Sets globals SELECTED_NAME and GAME_CMD.
# ---------------------------------------------------------------------------
resolve_game() {
    if [[ -n "$GAME_NAME" ]]; then
        # Direct positional match — skip fzf
        local exists
        exists=$(jq -r --arg name "$GAME_NAME" \
            'any(.[]; .name == $name)' "$CONFIG_FILE")

        if [[ "$exists" != "true" ]]; then
            echo "thuum: game '$GAME_NAME' not found in $CONFIG_FILE" >&2
            exit 1
        fi

        local match
        match=$(jq -r --arg name "$GAME_NAME" \
            '.[] | select(.name == $name) | .cmd // empty' "$CONFIG_FILE")

        if [[ -z "$match" ]]; then
            echo "thuum: game '$GAME_NAME' has no cmd field in $CONFIG_FILE" >&2
            exit 1
        fi

        SELECTED_NAME="$GAME_NAME"
        GAME_CMD="$match"
        return
    fi

    # Interactive fzf selection
    local count
    count=$(jq 'length' "$CONFIG_FILE")
    if [[ "$count" -eq 0 ]]; then
        echo "thuum: no games configured in $CONFIG_FILE" >&2
        echo "Add entries to the JSON array, e.g.:" >&2
        echo '  [{"name":"Minecraft","cmd":"java -jar ~/minecraft.jar"}]' >&2
        exit 1
    fi

    local selection
    selection=$(jq -r '.[].name' "$CONFIG_FILE" \
        | fzf --prompt="Select a game: " \
            --layout=reverse --border=rounded \
            --preview="jq -r --arg name {} '
                def ft: if . == null or . == 0 then \"0m\"
                         elif . < 60 then \"\(.)m\"
                         else \"\(./60|floor)h \(.%60)m\" end;
                .[] | select(.name == \$name) |
                \"  ⏱  Playtime:      \(.stats.playtime_minutes // 0 | ft)\n  🕐  Last played:   \(.stats.last_played // \"never\")\n  ▶   Command:        \(.cmd // \"N/A\")\"
            ' \"$CONFIG_FILE\"" \
            --preview-window=right:35%) || true

    if [[ -z "$selection" ]]; then
        exit 0
    fi

    SELECTED_NAME="$selection"
    GAME_CMD=$(jq -r --arg name "$SELECTED_NAME" \
        '.[] | select(.name == $name) | .cmd // empty' "$CONFIG_FILE")

    if [[ -z "$GAME_CMD" ]]; then
        echo "thuum: game '$selection' has no cmd field" >&2
        exit 1
    fi
}

# ---------------------------------------------------------------------------
# update_last_played — atomically write last_played date for the given game
# ---------------------------------------------------------------------------
update_last_played() {
    local name="$1"
    local date_str
    date_str=$(date +%Y-%m-%d)
    local tmp
    tmp=$(mktemp "$CONFIG_DIR/games.json.XXXXXX")

    if ! jq --arg name "$name" --arg date "$date_str" \
        'map(if .name == $name then .stats |= ((. // {}) + {last_played: $date}) else . end)' \
        "$CONFIG_FILE" > "$tmp" 2>/dev/null; then
        echo "thuum: failed to update last_played for '$name'" >&2
        rm -f "$tmp"
        return 1
    fi

    if ! jq empty "$tmp" 2>/dev/null; then
        echo "thuum: invalid JSON after writing last_played — config not updated" >&2
        rm -f "$tmp"
        return 1
    fi

    mv "$tmp" "$CONFIG_FILE"
}

# ---------------------------------------------------------------------------
# write_playtime — accumulate elapsed minutes atomically
# ---------------------------------------------------------------------------
write_playtime() {
    local name="$1"
    local start_epoch="$2"
    local now_epoch
    now_epoch=$(date +%s)
    local elapsed=$(( (now_epoch - start_epoch) / 60 ))

    # Skip 0-minute sessions (game exited too quickly or clock glitch)
    if [[ "$elapsed" -le 0 ]]; then
        return 0
    fi

    local tmp
    tmp=$(mktemp "$CONFIG_DIR/games.json.XXXXXX")

    if ! jq --arg name "$name" --argjson mins "$elapsed" \
        'map(if .name == $name then .stats |= ((. // {}) + {playtime_minutes: ((.playtime_minutes // 0) + $mins)}) else . end)' \
        "$CONFIG_FILE" > "$tmp" 2>/dev/null; then
        echo "thuum: failed to write playtime for '$name'" >&2
        rm -f "$tmp"
        return 1
    fi

    if ! jq empty "$tmp" 2>/dev/null; then
        echo "thuum: invalid JSON after writing playtime — config not updated" >&2
        rm -f "$tmp"
        return 1
    fi

    mv "$tmp" "$CONFIG_FILE"
}

# ---------------------------------------------------------------------------
# launch_detached — run game in background via watcher subshell
# The watcher records full playtime after the game exits.
# Parent disowns the watcher and returns immediately so the terminal is free.
# ---------------------------------------------------------------------------
launch_detached() {
    local name="$1"
    local cmd="$2"
    local start_epoch="$3"

    # Spawn a watcher subshell:
    #   1. Launch the game with nohup (immune to SIGHUP)
    #   2. Wait for it to finish
    #   3. Write accumulated playtime
    (
        nohup bash -c "eval \"$cmd\"" >/dev/null 2>&1 &
        local game_pid=$!
        wait "$game_pid" 2>/dev/null || true
        write_playtime "$name" "$start_epoch"
    ) &
    local watcher_pid=$!
    disown "$watcher_pid"
}

# ---------------------------------------------------------------------------
# launch_attached — run game in foreground with EXIT trap for playtime
# ---------------------------------------------------------------------------
launch_attached() {
    local name="$1"
    local cmd="$2"
    local start_epoch="$3"

    # When the shell exits (game closes, Ctrl-C, whatever), write playtime
    trap "write_playtime '$name' '$start_epoch'" EXIT

    eval "$cmd"
}

# ---------------------------------------------------------------------------
# main — wire everything together
# ---------------------------------------------------------------------------
main() {
    parse_args "$@"
    validate_deps
    load_config
    resolve_game

    # Pre-launch: stamp last_played date
    update_last_played "$SELECTED_NAME"

    local start_epoch
    start_epoch=$(date +%s)

    if $LOGS_MODE; then
        launch_attached "$SELECTED_NAME" "$GAME_CMD" "$start_epoch"
    else
        launch_detached "$SELECTED_NAME" "$GAME_CMD" "$start_epoch"
    fi
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
main "$@"
