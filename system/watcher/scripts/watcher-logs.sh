#!/bin/zsh
# description: Tail watcher logs
set -euo pipefail
# SKILL_DIR from zenix dispatcher, fallback to WATCHER_DIR from shell env
: "${SKILL_DIR:=$WATCHER_DIR}"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"
source "$SKILL_DIR/lib/watcher-utils.sh"

name="${1:-}"
[[ -z "$name" ]] && { err "Usage: watcher logs <name>"; exit 1; }
log_file=$(get_log_file "$name")
[[ -f "$log_file" ]] && tail -f "$log_file" || { err "No log: $name"; exit 1; }
