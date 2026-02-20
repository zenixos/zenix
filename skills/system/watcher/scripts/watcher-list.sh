#!/bin/zsh
# description: List discovered watchers
set -euo pipefail
# SKILL_DIR from zenix dispatcher, fallback to WATCHER_DIR from shell env
: "${SKILL_DIR:=$WATCHER_DIR}"
source "$SKILL_DIR/lib/yaml-parse.sh"
source "$SKILL_DIR/lib/watcher-utils.sh"

main() {
    local style="--group"; [[ "${1:-}" == "--inline" ]] && style="--inline"
    {
        while IFS= read -r f; do
            local name=$(get_watcher_name "$f") type=$(yaml_get "$f" "type") desc=$(yaml_get "$f" "description")
            local skill=$(echo "$f" | sed -E 's|.*/skills/[^/]+/([^/]+)/watchers/.*|\1|')
            printf '%s\t%s\t%s\t%s\n' "$skill" "$name" "$type" "${desc:-(no description)}"
        done < <(discover_watchers)
    } | "$ZENIX_ROOT/skills/system/zenix/lib/list-format.sh" "$style"
}
main "$@"
