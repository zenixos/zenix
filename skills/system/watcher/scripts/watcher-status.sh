#!/bin/zsh
# description: Show watcher status
set -euo pipefail
# SKILL_DIR from zenix dispatcher, fallback to WATCHER_DIR from shell env
: "${SKILL_DIR:=$WATCHER_DIR}"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"
source "$SKILL_DIR/lib/yaml-parse.sh"
source "$SKILL_DIR/lib/watcher-utils.sh"

show_status() {
    local f="$1" name=$(get_watcher_name "$1") type=$(yaml_get "$1" "type")
    case "$type" in
        fswatch) is_running "$name" && echo -e "  ${GREEN}[running]${NC} $name (PID: $(cat "$(get_pid_file "$name")"))" || echo -e "  ${RED}[stopped]${NC} $name" ;;
        cron) crontab -l 2>/dev/null | grep -q "# watchers:$name" && echo -e "  ${GREEN}[active]${NC} $name (cron)" || echo -e "  ${RED}[inactive]${NC} $name" ;;
    esac
}

echo -e "${BLUE}[watchers]${NC} Status:"
found=false; while IFS= read -r f; do found=true; show_status "$f"; done < <(discover_watchers)
$found || echo "  No watchers found"
