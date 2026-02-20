#!/usr/bin/env zsh
# description: Start or resume agent session
#
# Usage:
#   agent "prompt"                       New session (default mode)
#   agent --mode once "prompt"           New session with mode
#   agent                                Open claude interactively
#
# Internal (from agent-resume.sh):
#   agent --resume UUID --project DIR "prompt"
#
set -euo pipefail

: "${SKILL_DIR:=$AGENT_DIR}"

source "$SKILL_DIR/lib/framework.sh"
source "$SKILL_DIR/lib/agent-utils.sh"
source "$SKILL_DIR/lib/session-index.sh"

# ─────────────────────────────────────────────────────────────
# Parse arguments
# ─────────────────────────────────────────────────────────────

MODE=""
MODEL=""
SYSTEM_PROMPT=""
SESSION_ID=""
PROJECT_ARG=""
RESUME=false
EXTRA_FLAGS=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --mode|-m)       MODE="$2"; shift 2 ;;
        --model)         MODEL="$2"; shift 2 ;;
        --system-prompt) SYSTEM_PROMPT="$2"; shift 2 ;;
        --project)       PROJECT_ARG="$2"; shift 2 ;;
        --resume)        RESUME=true; SESSION_ID="$2"; shift 2 ;;
        --*)             EXTRA_FLAGS+=("$1"); shift ;;
        *)               break ;;
    esac
done

PROMPT="${*:-}"

# No args at all: open claude interactively
if [[ -z "$PROMPT" && "$RESUME" == false ]]; then
    exec claude
fi

# ─────────────────────────────────────────────────────────────
# Resolve framework
# ─────────────────────────────────────────────────────────────

FRAMEWORK=$(fw_default)
COMMAND=$(fw_config "$FRAMEWORK" "command" "claude")
PREFIX=$(fw_config "$FRAMEWORK" "workspace_prefix" "cc")

# ─────────────────────────────────────────────────────────────
# Session + env setup (shared: new and resume)
# ─────────────────────────────────────────────────────────────

# Session ID: from arg (resume) or generate (new)
if [[ -z "$SESSION_ID" ]]; then
    SESSION_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
fi

# Derived identifiers
export SESSION_ID
export DISPLAY_ID="${PREFIX}-${SESSION_ID:0:8}"
export WORKSPACE="${HOME}/.workspace/${DISPLAY_ID}"
export PROJECT="${PROJECT_ARG:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"

# ─────────────────────────────────────────────────────────────
# Mode + model flags
# ─────────────────────────────────────────────────────────────

MODE="${MODE:-$(fw_config "$FRAMEWORK" "default_mode" "bypass")}"
MODE_FLAGS=$(fw_mode_flags "$FRAMEWORK" "$MODE")

if [[ -n "$MODEL" ]]; then
    MODEL_ID=$(sed -n "/^  ${MODEL}:/,/^  [a-z]/p" "$AGENT_DIR/config/provider.yaml" | \
        grep "model:" | head -1 | sed 's/.*model:[[:space:]]*//' | sed 's/#.*//' | xargs)
    EXTRA_FLAGS+=("--model" "${MODEL_ID:-$MODEL}")
fi

# ─────────────────────────────────────────────────────────────
# Build CLI args
# ─────────────────────────────────────────────────────────────

CLI_ARGS=()

# Mode flags
[[ -n "$MODE_FLAGS" ]] && CLI_ARGS+=(${=MODE_FLAGS})

if [[ "$RESUME" == true ]]; then
    CLI_ARGS+=("--resume" "$SESSION_ID")
else
    # New session: workspace, session-id, index
    mkdir -p "$WORKSPACE"
    CLI_ARGS+=("--session-id" "$SESSION_ID")
    CLI_ARGS+=("--add-dir" "$HOME/.workspace")
    session_index_add "$DISPLAY_ID" "$SESSION_ID" "$FRAMEWORK" "$PROJECT"

    # Prepend workspace context
    local WS_CONTEXT="# Session Info"$'\n'"display_id: ${DISPLAY_ID}"$'\n'"session_id: ${SESSION_ID}"$'\n'"workspace: ${WORKSPACE}"$'\n'"project: ${PROJECT}"
    SYSTEM_PROMPT="${WS_CONTEXT}"$'\n\n'"${SYSTEM_PROMPT}"
fi

[[ -n "$SYSTEM_PROMPT" ]] && CLI_ARGS+=("--append-system-prompt" "$SYSTEM_PROMPT")

# Extra flags and prompt
CLI_ARGS+=(${EXTRA_FLAGS[@]+"${EXTRA_FLAGS[@]}"})
[[ -n "$PROMPT" ]] && CLI_ARGS+=("$PROMPT")

# ─────────────────────────────────────────────────────────────
# Rebuild hooks and execute via framework command
# ─────────────────────────────────────────────────────────────

"$ZENIX_ROOT/skills/system/hook/scripts/build.sh" >/dev/null 2>&1 || true

if [[ "$MODE" != "once" ]] && [[ "$RESUME" == false ]] && command -v zmx &>/dev/null; then
    exec zmx attach "$DISPLAY_ID" "$COMMAND" "${CLI_ARGS[@]}"
else
    exec "$COMMAND" "${CLI_ARGS[@]}"
fi
