#!/bin/zsh
# description: Create new skill from template in local/
#
# zenix create - create new skill from template (always in local/)
#
# Templates are distributed across system skills:
#   - zenix: core structure (run, env, SKILL.md, scripts/, lib/, config/)
#   - agent: agent definitions (agents/)
#   - watcher: watcher configs (watchers/)
#   - hook: hook configs (hooks/)
#   - work: protection settings (protection.yaml)
#   - service: service configs (service/)
#
# Usage:
#   zenix create <name>
#

set -euo pipefail

SKILLS_DIR="$ZENIX_ROOT/skills"
DATA_ROOT="$ZENIX_ROOT/data"
ZENIX_DIR="$SKILLS_DIR/system/zenix"
SYSTEM_DIR="$SKILLS_DIR/system"

source "$ZENIX_DIR/lib/output-format.sh"

main() {
    local name="${1:-}"

    if [[ -z "$name" ]]; then
        echo "Usage: zenix create <name>"
        exit 1
    fi

    # Reserved names
    case "$name" in
        list|create|convert|doctor|help|-h|--help)
            err "Cannot create skill with reserved name: $name"
            exit 1
            ;;
    esac

    # Always create in local/ category
    local category="local"
    mkdir -p "$SKILLS_DIR/$category"

    local skill_dir="$SKILLS_DIR/$category/$name"
    local data_dir="$DATA_ROOT/$name"

    if [[ -d "$skill_dir" ]]; then
        err "Skill already exists: $skill_dir"
        exit 1
    fi

    echo -e "${BLUE}Creating skill:${NC} $name"

    # Copy zenix core template first
    local zenix_template="$ZENIX_DIR/templates/_starter"
    if [[ -d "$zenix_template" ]]; then
        cp -r "$zenix_template" "$skill_dir"
        ok "Copied core template"
    else
        err "Core template not found: $zenix_template"
        exit 1
    fi

    # Merge templates from other system skills
    local merged=0
    for system_skill in "$SYSTEM_DIR"/*/; do
        local skill_name=$(basename "$system_skill")
        [[ "$skill_name" == "zenix" ]] && continue  # Already copied

        local starter_dir="$system_skill/templates/_starter"
        [[ -d "$starter_dir" ]] || continue

        # Copy contents, merging into skill_dir
        cp -r "$starter_dir"/* "$skill_dir"/ 2>/dev/null || true
        ((merged++))
    done
    [[ $merged -gt 0 ]] && ok "Merged templates from $merged system skills"

    # Rename template script to skill name
    if [[ -f "$skill_dir/scripts/{{name}}.sh" ]]; then
        mv "$skill_dir/scripts/{{name}}.sh" "$skill_dir/scripts/$name.sh"
    fi

    # Replace placeholders: {{name}} and {{NAME}}
    local name_upper=$(echo "$name" | tr '[:lower:]-' '[:upper:]_')
    find "$skill_dir" -type f -exec sed -i '' \
        -e "s/{{name}}/$name/g" \
        -e "s/{{NAME}}/$name_upper/g" \
        {} \;
    ok "Replaced placeholders"

    # Make run and scripts executable
    chmod +x "$skill_dir/run"
    find "$skill_dir/scripts" -name "*.sh" -exec chmod +x {} \; 2>/dev/null || true
    ok "Set executable permissions"

    # Create data directory and symlink
    mkdir -p "$data_dir"
    ln -s "$data_dir" "$skill_dir/data"
    ok "Created data symlink → $data_dir"

    # Remove .gitkeep files (they were just for git tracking)
    find "$skill_dir" -name ".gitkeep" -delete 2>/dev/null || true

    echo ""
    echo -e "${GREEN}Skill created:${NC} $skill_dir"
    echo ""
    echo "Next steps:"
    echo "  1. Edit $skill_dir/SKILL.md (add description)"
    echo "  2. Edit $skill_dir/scripts/$name.sh (default command)"
    echo "  3. Add more commands: scripts/$name-<cmd>.sh"
    echo "  4. Run: zenix $name"
}

main "$@"
