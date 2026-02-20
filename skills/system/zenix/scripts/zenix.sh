#!/bin/zsh
# description: Route to other skills (default command)
#
# This is the fallback when no zenix-<cmd>.sh matches.
# Routes: zenix <skill> [args] → skill/run [args]
#
set -euo pipefail

SKILLS_DIR="$ZENIX_ROOT/skills"

source "$SKILL_DIR/lib/output-format.sh"
source "$SKILL_DIR/lib/skill-hooks.sh"

# ─────────────────────────────────────────────────────────────
# route_skill - find and execute a skill (local or remote)
# ─────────────────────────────────────────────────────────────
route_skill() {
    local skill_name="$1"
    shift

    # Find skill run script
    local run_script=$(find "$SKILLS_DIR" -maxdepth 3 -path "*/$skill_name/run" 2>/dev/null | head -1)

    if [[ -z "$run_script" ]] || [[ ! -x "$run_script" ]]; then
        # Check if skill has scripts/ directory (auto-route without run)
        local skill_dir=$(find "$SKILLS_DIR" -maxdepth 2 -type d -name "$skill_name" 2>/dev/null | head -1)
        if [[ -n "$skill_dir" && -d "$skill_dir/scripts" ]]; then
            local category=$(basename "$(dirname "$skill_dir")")
            export ZENIX_SKILL_NAME="$skill_name"
            export ZENIX_SKILL_CATEGORY="$category"
            export ZENIX_SKILL_ARGS="$*"
            export SKILL_DIR="$skill_dir"

            run_skill_hooks "SkillStart"
            [[ -f "$skill_dir/env" ]] && source "$skill_dir/env"

            # Use skill_cmd for auto-routing
            source "$ZENIX_DIR/lib/skill-router.sh"
            skill_cmd "$@"
            local exit_code=$?

            export ZENIX_SKILL_EXIT="$exit_code"
            run_skill_hooks "SkillEnd"
            return $exit_code
        fi

        # Check if skill exists but has no run and no scripts/
        local skill_md=$(find "$SKILLS_DIR" -maxdepth 3 -path "*/$skill_name/SKILL.md" 2>/dev/null | head -1)
        if [[ -n "$skill_md" ]]; then
            err "'$skill_name' is info-only (no run script or scripts/)"
            echo ""
            echo "View documentation:"
            echo "  cat $(dirname "$skill_md")/SKILL.md"
            exit 1
        fi

        # Try remote service
        local service_proxy="$SKILLS_DIR/system/service/lib/proxy.sh"
        if [[ -f "$service_proxy" ]]; then
            source "$service_proxy"
            refresh_cache_if_needed "$skill_name"

            if is_remote_skill "$skill_name"; then
                local command="${1:-}"
                shift 2>/dev/null || true
                invoke_remote "$skill_name" "$command" "$@"
                return $?
            fi
        fi

        err "Skill not found: $skill_name"
        echo ""
        echo "Run 'zenix' to see available skills."
        echo "Run 'zenix service scan' to discover remote services."
        exit 1
    fi

    # Execute skill with hooks
    local skill_dir=$(dirname "$run_script")
    local category=$(basename "$(dirname "$skill_dir")")

    export ZENIX_SKILL_NAME="$skill_name"
    export ZENIX_SKILL_CATEGORY="$category"
    export ZENIX_SKILL_ARGS="$*"
    export SKILL_DIR="$skill_dir"

    run_skill_hooks "SkillStart"
    [[ -f "$skill_dir/env" ]] && source "$skill_dir/env"

    "$run_script" "$@"
    local exit_code=$?

    export ZENIX_SKILL_EXIT="$exit_code"
    run_skill_hooks "SkillEnd"
    return $exit_code
}

# ─────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────
if [[ -z "${1:-}" ]]; then
    # No args: show skill list
    exec "$SKILL_DIR/scripts/zenix-list.sh"
fi

route_skill "$@"
