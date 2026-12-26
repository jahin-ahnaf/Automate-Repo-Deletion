#!/usr/bin/env bash

set -euo pipefail

SCRIPT_NAME="grm"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET="$SCRIPT_DIR/deleteRepo.sh"
DEST_DIR="${PREFIX:-$HOME/.local/bin}"
DEST="$DEST_DIR/$SCRIPT_NAME"

if [[ ! -f "$TARGET" ]]; then
    echo "Error: $TARGET not found." >&2
    exit 1
fi

chmod +x "$TARGET"
mkdir -p "$DEST_DIR"
ln -sfn "$TARGET" "$DEST"

echo "Installed '$SCRIPT_NAME' -> $TARGET"

case ":$PATH:" in
    *":$DEST_DIR:"*)
        ;;
    *)
        echo
        echo "Note: $DEST_DIR is not in your PATH."
        echo "Add this line to your shell profile (~/.bashrc, ~/.zshrc, etc.):"
        echo "  export PATH=\"$DEST_DIR:\$PATH\""
        ;;
esac

echo "Run '$SCRIPT_NAME --version' to verify the installation."
