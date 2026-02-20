#!/usr/bin/env zsh
# description: Run agent from template or list templates
#
# Usage:
#   agent skill                     List available templates
#   agent skill <name> "prompt"     Run agent with template
#
set -euo pipefail

: "${SKILL_DIR:=$AGENT_DIR}"

source "$SKILL_DIR/lib/frontmatter.sh"
source "$SKILL_DIR/lib/agent-utils.sh"

# No args: list available agent templates
if [[ -z "${1:-}" ]]; then
    local agents=("$ZENIX_ROOT/skills"/*/*/agents/*.md(N))
    [[ ${#agents[@]} -eq 0 ]] && { echo "No agents found."; exit 0; }
    for f in "${agents[@]}"; do
        [[ -f "$f" ]] || continue
        local name=$(basename "$f" .md)
        local skill=$(basename "$(dirname "$(dirname "$f")")")
        local desc=$(grep "^description:" "$f" 2>/dev/null | sed 's/description:[[:space:]]*//' | head -1)
        printf '  %-12s %-10s %s\n' "$name" "($skill)" "${desc:-(no description)}"
    done
    exit 0
fi

# Resolve agent template
AGENT_NAME="$1"; shift
AGENT_FILE=$(find_agent "$AGENT_NAME" 2>/dev/null) || {
    echo "Agent not found: $AGENT_NAME" >&2
    exit 1
}

PROMPT="${*:-}"
if [[ -z "$PROMPT" ]]; then
    echo "Usage: agent skill $AGENT_NAME \"prompt\"" >&2
    exit 1
fi

# Read template: mode from frontmatter, body as system prompt
AGENT_MODE=$(parse_frontmatter "$AGENT_FILE" "mode")
AGENT_SKILLS=$(parse_frontmatter "$AGENT_FILE" "skills")
AGENT_PROMPT=$(get_body "$AGENT_FILE")

# Build system prompt: agent instructions + skills
SYSTEM_PROMPT="$AGENT_PROMPT"
SKILLS_SPEC="${AGENT_SKILLS:-all}"
SKILLS_CONTENT=$(resolve_skills "$SKILLS_SPEC")
if [[ -n "$SKILLS_CONTENT" ]]; then
    [[ -n "$SYSTEM_PROMPT" ]] && SYSTEM_PROMPT+=$'\n\n'
    SYSTEM_PROMPT+="# Skills"$'\n\n'"$SKILLS_CONTENT"
fi

# Delegate to agent
ARGS=()
[[ -n "$AGENT_MODE" ]] && ARGS+=("--mode" "$AGENT_MODE")
[[ -n "$SYSTEM_PROMPT" ]] && ARGS+=("--system-prompt" "$SYSTEM_PROMPT")
ARGS+=("$PROMPT")

exec "$SKILL_DIR/scripts/agent.sh" "${ARGS[@]}"
