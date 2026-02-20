#!/bin/zsh
# description: List available skills with optional filtering
#
# zenix list - show available skills (with optional filtering)
#
# Usage:
#   zenix list                  # all skills
#   zenix list system           # category filter
#   zenix list work browser     # individual skills
#   zenix list --inline         # flat list
#

set -euo pipefail

SKILLS_DIR="$ZENIX_ROOT/skills"
ZENIX_DIR="$SKILLS_DIR/system/zenix"

source "$ZENIX_DIR/lib/output-format.sh"

main() {
    local style="--group"
    local filters=()

    # Parse args
    for arg in "$@"; do
        case "$arg" in
            --inline) style="--inline" ;;
            --group)  style="--group" ;;
            *)        filters+=("$arg") ;;
        esac
    done

    # Generate TSV and pipe to formatter
    {
        for skill_md in "$SKILLS_DIR"/*/*/SKILL.md; do
            [[ -f "$skill_md" ]] || continue

            local skill_dir=$(dirname "$skill_md")
            local name=$(basename "$skill_dir")
            local category=$(basename "$(dirname "$skill_dir")")

            # Apply filter (match category or skill name)
            if [[ ${#filters[@]} -gt 0 ]]; then
                local match=false
                for f in "${filters[@]}"; do
                    [[ "$category" == "$f" || "$name" == "$f" ]] && match=true
                done
                $match || continue
            fi

            # Parse description
            local desc=$(grep "^description:" "$skill_md" 2>/dev/null | sed 's/description:[[:space:]]*//' | head -1)
            [[ -z "$desc" ]] && desc="(no description)"

            # Tag: info only if no run script
            local tag=""
            [[ ! -x "$skill_dir/run" ]] && tag="info only"

            # TSV: category, name, tag, description
            printf '%s\t%s\t%s\t%s\n' "$category" "$name" "$tag" "$desc"
        done
    } | "$ZENIX_DIR/lib/list-format.sh" "$style"

    # Footer only if no filters (interactive use)
    if [[ ${#filters[@]} -eq 0 && "$style" == "--group" ]]; then
        echo ""
        echo -e "${DIM}Use \`zenix <skill>\` to run a skill.${NC}"
    fi
}

main "$@"
