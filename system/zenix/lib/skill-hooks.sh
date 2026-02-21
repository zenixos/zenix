#!/bin/zsh
#
# hooks.sh - Runtime hook execution for zenix skills
#
# Functions:
#   run_skill_hooks - Execute SkillStart/SkillEnd hooks
#

SKILLS_DIR="${SKILLS_DIR:-$ZENIX_ROOT/skills}"

# ─────────────────────────────────────────────────────────────
# run_skill_hooks - execute SkillStart/SkillEnd hooks
# ─────────────────────────────────────────────────────────────
run_skill_hooks() {
    local event="$1"

    for yaml_file in "$SKILLS_DIR"/*/*/hooks/settings.yaml; do
        [[ -f "$yaml_file" ]] || continue

        local hook_skill_dir=$(dirname "$(dirname "$yaml_file")")

        # Parse YAML and find matching hooks
        if command -v yq &>/dev/null; then
            yq -o=json '.' "$yaml_file" 2>/dev/null
        else
            python3 -c "
import yaml, json
with open('$yaml_file') as f:
    data = yaml.safe_load(f)
print(json.dumps(data if data else []))
" 2>/dev/null || echo '[]'
        fi | jq -r --arg event "$event" '.[] | select(.event == $event) | .script' | while read -r script; do
            [[ -z "$script" ]] && continue
            local hook_script="$hook_skill_dir/hooks/$script"
            if [[ -x "$hook_script" ]]; then
                "$hook_script" 2>/dev/null || true
            fi
        done
    done
}
