#!/bin/zsh
# description: Add a path to file watch via symlink
set -euo pipefail
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"

WATCH_DIR="$ZENIX_DIR/data/watcher"

[[ -z "${1:-}" ]] && { echo "Usage: watcher add <path>"; exit 1; }

path="$1"
[[ ! -e "$path" ]] && { err "Path not found: $path"; exit 1; }

# Resolve to absolute path
abs_path="$(cd "$(dirname "$path")" && pwd)/$(basename "$path")"

# Create hash-based symlink name
hash=$(echo "$abs_path" | md5 2>/dev/null || echo "$abs_path" | md5sum | cut -d' ' -f1)
hash="${hash[1,8]}"

mkdir -p "$WATCH_DIR"
ln -sf "$abs_path" "$WATCH_DIR/$hash"

ok "Added watch: $abs_path"
echo "Symlink: $WATCH_DIR/$hash"
