#!/bin/zsh
# description: Stop watchers
set -euo pipefail
# SKILL_DIR from zenix dispatcher, fallback to WATCHER_DIR from shell env
: "${SKILL_DIR:=$WATCHER_DIR}"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"
source "$SKILL_DIR/lib/yaml-parse.sh"
source "$SKILL_DIR/lib/watcher-utils.sh"

stop_watcher() {
    local f="$1" name=$(get_watcher_name "$1") type=$(yaml_get "$1" "type")
    case "$type" in
        fswatch)
            local pf=$(get_pid_file "$name")
            [[ -f "$pf" ]] && { pkill -P "$(cat "$pf")" 2>/dev/null; kill "$(cat "$pf")" 2>/dev/null; rm -f "$pf"; ok "Stopped $name"; } || warn "$name not running"
            ;;
        cron)
            local marker="# watchers:$name"
            crontab -l 2>/dev/null | grep -q "$marker" && { crontab -l | grep -v "$marker" | crontab -; ok "Removed cron: $name"; } || warn "No cron: $name"
            ;;
    esac
}

name="${1:-}"
if [[ -n "$name" ]]; then
    f=$(find_yaml_by_name "$name") || { err "Not found: $name"; exit 1; }
    stop_watcher "$f"
else
    echo -e "${BLUE}[watchers]${NC} Stopping all..."
    while IFS= read -r f; do stop_watcher "$f"; done < <(discover_watchers)
fi
