#!/usr/bin/env zsh
# description: Interactive session picker
#
# Usage:
#   agent list          Pick session interactively with fzf
#
set -euo pipefail

: "${SKILL_DIR:=$AGENT_DIR}"

source "$SKILL_DIR/lib/framework.sh"

MEMORY_BASE="${ZENIX_DATA:-$HOME/.zenix/data}/memory/sessions"

# Gather sessions: running (zmx) + saved (YAML memory)
{
    # Running zmx sessions
    if command -v zmx &>/dev/null; then
        zmx list --short 2>/dev/null | while read -r name; do
            printf '%s\t%s\t%s\n' "$name" "(running)" ""
        done
    fi

    # Saved sessions from YAML memory
    if [[ -d "$MEMORY_BASE" ]]; then
        fd -e yaml --type f . "$MEMORY_BASE" 2>/dev/null | while read -r f; do
            id=$(basename "$f" .yaml)
            summary=$(grep "^summary:" "$f" 2>/dev/null | head -1 | sed "s/summary:[[:space:]]*//" | sed "s/^['\"]//;s/['\"]$//" | cut -c1-60)
            date=$(grep "^created:" "$f" 2>/dev/null | head -1 | sed "s/created:[[:space:]]*//" | cut -c1-10)
            fw=$(basename "$(dirname "$f")")
            prefix=$(fw_config "$fw" "workspace_prefix" "cc")
            printf '%s-%.8s\t%s\t%s\n' "$prefix" "$id" "${date:--}" "${summary:-(no summary)}"
        done
    fi
} | sort -t$'\t' -k2 -r | \
    fzf --delimiter='\t' --with-nth=1,2,3 --header='Select session' --preview-window=hidden | {
    read -r selection
    [[ -z "$selection" ]] && exit 0
    session_id=$(echo "$selection" | cut -f1)
    exec "$SKILL_DIR/scripts/agent-resume.sh" "$session_id"
}
