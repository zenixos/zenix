#!/bin/zsh
# description: Remove a path from file watch
set -euo pipefail
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"

WATCH_DIR="$ZENIX_DIR/data/watcher"

[[ -z "${1:-}" ]] && { echo "Usage: watcher remove <path-or-hash>"; exit 1; }

input="$1"

# Check if input is a hash (8 chars) or a path
if [[ ${#input} -eq 8 && -L "$WATCH_DIR/$input" ]]; then
    rm -f "$WATCH_DIR/$input"
    ok "Removed watch: $input"
else
    # Treat as path, find matching symlink
    abs_path="$(cd "$(dirname "$input")" 2>/dev/null && pwd)/$(basename "$input")" 2>/dev/null || abs_path="$input"
    hash=$(echo "$abs_path" | md5 2>/dev/null || echo "$abs_path" | md5sum | cut -d' ' -f1)
    hash="${hash[1,8]}"

    if [[ -L "$WATCH_DIR/$hash" ]]; then
        rm -f "$WATCH_DIR/$hash"
        ok "Removed watch: $abs_path"
    else
        err "Not found: $input"
        exit 1
    fi
fi
