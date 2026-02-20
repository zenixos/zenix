#!/bin/zsh
#
# rebuild-if-stale.sh - Auto-rebuild hooks when yaml configs change
#
# Runs on SessionStart to ensure Claude Code has latest hook configuration.
# Fast timestamp check - only rebuilds if any settings.yaml is newer than settings.json.
#
set -euo pipefail

SKILLS_DIR="${SKILLS_DIR:-$ZENIX_ROOT/skills}"
settings="$ZENIX_ROOT/.claude/settings.json"

# No settings = nothing to check (first run handled by hook build)
[[ -f "$settings" ]] || exit 0

for yaml in "$SKILLS_DIR"/*/*/hooks/settings.yaml; do
    [[ -f "$yaml" ]] || continue
    if [[ "$yaml" -nt "$settings" ]]; then
        "$SKILLS_DIR/system/hook/scripts/hook-build.sh" >/dev/null 2>&1 || true
        break
    fi
done
