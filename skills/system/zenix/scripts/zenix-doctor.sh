#!/bin/zsh
# description: Validate skill conventions and fix issues
#
# zenix doctor - verify skill follows conventions
#
# Usage:
#   zenix doctor           # check all skills
#   zenix doctor <name>    # check specific skill
#   zenix doctor --fix     # check and fix issues
#

set -euo pipefail

SKILLS_DIR="$ZENIX_ROOT/skills"
ZENIX_DIR="$SKILLS_DIR/system/zenix"

source "$ZENIX_DIR/lib/output-format.sh"
source "$ZENIX_DIR/lib/bins.sh"

FIX_MODE=false

# ─────────────────────────────────────────────────────────────
# check_skill - validate a single skill directory
# ─────────────────────────────────────────────────────────────
check_skill() {
    local skill_dir="$1"
    local name=$(basename "$skill_dir")
    local category=$(basename "$(dirname "$skill_dir")")
    local issues=0

    echo -e "${BLUE}[${category}/${name}]${NC}"

    # SKILL.md exists
    if [[ -f "$skill_dir/SKILL.md" ]]; then
        ok "SKILL.md"

        # Has frontmatter with name and description
        if head -1 "$skill_dir/SKILL.md" | grep -q "^---"; then
            if grep -q "^name:" "$skill_dir/SKILL.md" && grep -q "^description:" "$skill_dir/SKILL.md"; then
                ok "frontmatter (name, description)"
            else
                warn "frontmatter missing name or description"
                ((issues++))
            fi
        else
            warn "missing frontmatter"
            ((issues++))
        fi
    else
        err "SKILL.md missing"
        ((issues++))
    fi

    # run is executable (if exists)
    if [[ -f "$skill_dir/run" ]]; then
        if [[ -x "$skill_dir/run" ]]; then
            ok "run executable"
        else
            if $FIX_MODE; then
                chmod +x "$skill_dir/run"
                ok "run executable (fixed)"
            else
                err "run not executable"
                ((issues++))
            fi
        fi
    fi

    # watchers/*.yaml have name and type (if any exist)
    if [[ -d "$skill_dir/watchers" ]]; then
        for yaml in "$skill_dir/watchers"/*.yaml; do
            [[ -f "$yaml" ]] || continue
            local yaml_name=$(basename "$yaml")

            if grep -q "^name:" "$yaml" && grep -q "^type:" "$yaml"; then
                ok "watchers/$yaml_name"
            else
                err "watchers/$yaml_name missing name or type"
                ((issues++))
            fi
        done
    fi

    # data symlink valid (if exists)
    if [[ -L "$skill_dir/data" ]]; then
        if [[ -d "$skill_dir/data" ]]; then
            ok "data symlink"
        else
            err "data symlink broken"
            ((issues++))
        fi
    fi

    # hooks are executable (if any exist)
    if [[ -d "$skill_dir/hooks" ]]; then
        for hook in "$skill_dir/hooks"/*.sh; do
            [[ -f "$hook" ]] || continue
            local hook_name=$(basename "$hook")

            if [[ -x "$hook" ]]; then
                ok "hooks/$hook_name"
            else
                err "hooks/$hook_name not executable"
                ((issues++))
            fi
        done
    fi

    # Summary
    if [[ $issues -gt 0 ]]; then
        echo -e "  ${RED}$issues issue(s)${NC}"
        return 1
    fi
    return 0
}

# ─────────────────────────────────────────────────────────────
# check_hooks_scope - validate hooks have scope field
# ─────────────────────────────────────────────────────────────
check_hooks_scope() {
    local skill_dir="$1"
    local issues=0

    local settings_yaml="$skill_dir/hooks/settings.yaml"
    [[ -f "$settings_yaml" ]] || return 0

    # Check each hook entry has scope field
    local hooks_without_scope
    if command -v yq &>/dev/null; then
        hooks_without_scope=$(yq -o=json '.' "$settings_yaml" 2>/dev/null | \
            jq -r '.[] | select(.scope == null) | .event' 2>/dev/null)
    else
        hooks_without_scope=$(python3 -c "
import yaml, json
with open('$settings_yaml') as f:
    data = yaml.safe_load(f)
for hook in (data or []):
    if 'scope' not in hook:
        print(hook.get('event', 'unknown'))
" 2>/dev/null)
    fi

    if [[ -n "$hooks_without_scope" ]]; then
        while IFS= read -r event; do
            err "hook '$event' missing scope field"
            ((issues++))
        done <<< "$hooks_without_scope"
    fi

    return $issues
}

# ─────────────────────────────────────────────────────────────
# check_all_bins - check bin symlinks status
# ─────────────────────────────────────────────────────────────
check_all_bins() {
    echo -e "${BLUE}[bins]${NC}"

    if check_bins 2>/dev/null; then
        ok "bin symlinks in sync"
        return 0
    else
        if $FIX_MODE; then
            echo "Fixing bin symlinks..."
            sync_bins --verbose
            ok "bin symlinks fixed"
            return 0
        else
            warn "run 'zenix doctor --fix' to fix"
            return 1
        fi
    fi
}

# ─────────────────────────────────────────────────────────────
# main
# ─────────────────────────────────────────────────────────────
main() {
    local name=""
    local exit_code=0

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --fix) FIX_MODE=true; shift ;;
            -*) echo "Unknown option: $1" >&2; exit 1 ;;
            *) name="$1"; shift ;;
        esac
    done

    if [[ -n "$name" ]]; then
        # Find skill by name
        local skill_dir=$(find "$SKILLS_DIR" -maxdepth 2 -type d -name "$name" | head -1)
        if [[ -z "$skill_dir" ]]; then
            err "Skill not found: $name"
            return 1
        fi
        check_skill "$skill_dir" || exit_code=1
        check_hooks_scope "$skill_dir" || exit_code=1
    else
        # Check all skills
        for skill_md in "$SKILLS_DIR"/*/*/SKILL.md; do
            [[ -f "$skill_md" ]] || continue
            local skill_dir=$(dirname "$skill_md")
            check_skill "$skill_dir" || exit_code=1
            check_hooks_scope "$skill_dir" || exit_code=1
            echo ""
        done

        # Check bins (global check)
        check_all_bins || exit_code=1
    fi

    return $exit_code
}

main "$@"
