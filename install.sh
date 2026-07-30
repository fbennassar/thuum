#!/bin/bash
# install.sh — standalone installer for thuum (no make required)
# Usage: bash install.sh
set -euo pipefail

BINDIR="${HOME}/.local/bin"
CONFIGDIR="${HOME}/.config/thuum"

echo "=== thuum installer ==="

# Create directories
mkdir -p "$BINDIR" "$CONFIGDIR"

# Install binary
cp thuum.sh "$BINDIR/thuum"
chmod +x "$BINDIR/thuum"
echo "→ Installed thuum to $BINDIR/thuum"

# Create config skeleton if missing
if [[ ! -f "$CONFIGDIR/games.json" ]]; then
    echo '[]' > "$CONFIGDIR/games.json"
    chmod 600 "$CONFIGDIR/games.json"
    echo "→ Created config skeleton at $CONFIGDIR/games.json (0600)"
else
    echo "→ Config already exists at $CONFIGDIR/games.json (left unchanged)"
fi

# PATH reminder
if ! echo "$PATH" | tr ':' '\n' | grep -qxF "$BINDIR"; then
    echo
    echo "⚠  $BINDIR is not in your PATH."
    echo "   Add this to your shell rc file:"
    echo "     export PATH=\"$BINDIR:\$PATH\""
fi

echo
echo "Done. Run 'thuum --help' to get started."
