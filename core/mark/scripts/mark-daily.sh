#!/bin/zsh
# description: View daily logs
set -euo pipefail
DAILY_DIR="$SKILL_DIR/data/Daily"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"

count_sessions() {
    grep -cE '^#{2,3} [0-9]{2}:[0-9]{2}' "$1" 2>/dev/null || echo "0"
}

cmd_list() {
    [[ ! -d "$DAILY_DIR" ]] && { echo "No logs."; return 0; }
    shopt -s nullglob; local files=("$DAILY_DIR"/*.md); shopt -u nullglob
    [[ ${#files[@]} -eq 0 ]] && { echo "No logs."; return 0; }
    
    printf "%-12s %s\n" "DATE" "SESSIONS"
    printf "%s\n" "─────────────────────"
    for f in $(printf '%s\n' "${files[@]}" | sort -r | head -10); do
        printf "%-12s %s\n" "$(basename "$f" .md)" "$(count_sessions "$f")"
    done
}

cmd_show() {
    local d="${1:-$(date +%Y-%m-%d)}"
    local file="$DAILY_DIR/${d}.md"
    [[ ! -f "$file" ]] && { echo "No log for: $d"; echo "File: $file"; return 0; }
    cat "$file"
}

case "${1:-}" in
    list) cmd_list ;;
    "") cmd_show ;;
    *) cmd_show "$1" ;;
esac
