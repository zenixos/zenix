#!/usr/bin/env zsh
# description: Resume an existing session
#
# Usage:
#   agent resume <cc-shortid> "prompt"          Resume via claude CLI
#   agent resume <cc-shortid> --yaml "prompt"   Resume via YAML + direct API
#
set -euo pipefail

: "${SKILL_DIR:=$AGENT_DIR}"

source "$SKILL_DIR/lib/sessions.sh"

# Parse arguments
YAML_MODE=false
PARTIAL_ID=""
PROMPT=""
EXTRA_FLAGS=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --yaml|-y) YAML_MODE=true; shift ;;
        --mode|-m) EXTRA_FLAGS+=("$1" "$2"); shift 2 ;;
        --*)       EXTRA_FLAGS+=("$1"); shift ;;
        *)
            if [[ -z "$PARTIAL_ID" ]]; then
                PARTIAL_ID="$1"; shift
            else
                PROMPT="$*"; break
            fi
            ;;
    esac
done

if [[ -z "$PARTIAL_ID" ]]; then
    echo "Usage: agent resume <session-id> [--yaml] \"prompt\"" >&2
    exit 1
fi

# Fast path: reattach to running zmx session (no flags, no yaml)
if [[ "$YAML_MODE" == false && ${#EXTRA_FLAGS[@]} -eq 0 ]] && \
   command -v zmx &>/dev/null && zmx list --short 2>/dev/null | grep -q "^${PARTIAL_ID}$"; then
    exec zmx attach "$PARTIAL_ID"
fi

# Resolve display_id → session_id + project dir
session_info=$(find_session "$PARTIAL_ID") || {
    echo "Session not found: $PARTIAL_ID" >&2
    exit 1
}
IFS=$'\t' read -r display_id session_id framework project_dir <<< "$session_info"

# cd to project dir
[[ -n "$project_dir" && -d "$project_dir" ]] && cd "$project_dir"

if [[ "$YAML_MODE" == true ]]; then
    # Direct API call with YAML context
    if [[ -z "$PROMPT" ]]; then
        echo "Usage: agent resume <id> --yaml \"prompt\"" >&2
        exit 1
    fi
    exec python3 "$SKILL_DIR/lib/yaml-api.py" \
        --session "$session_id" \
        --framework "$framework" \
        "$PROMPT"
fi

# Delegate to agent.sh with session info
ARGS=("--resume" "$session_id" "--project" "$project_dir" ${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"})
[[ -n "$PROMPT" ]] && ARGS+=("$PROMPT")

exec "$SKILL_DIR/scripts/agent.sh" "${ARGS[@]}"
