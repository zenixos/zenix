#!/bin/zsh
# description: Manage lessons learned
set -euo pipefail
LESSONS_DIR="$SKILL_DIR/data/Lessons"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"

count_lessons() {
    [[ -f "$1" ]] && grep -c '^### ' "$1" 2>/dev/null || echo "0"
}

cmd_list() {
    [[ ! -d "$LESSONS_DIR" ]] && { echo "No lessons."; return 0; }
    shopt -s nullglob; local files=("$LESSONS_DIR"/*.md); shopt -u nullglob
    [[ ${#files[@]} -eq 0 ]] && { echo "No lessons."; return 0; }
    
    local filter=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --skill) filter="$2"; shift 2 ;;
            *) shift ;;
        esac
    done
    
    printf "%-20s %s\n" "SKILL" "COUNT"
    printf "%s\n" "─────────────────────────"
    for f in "${files[@]}"; do
        local name=$(basename "$f" .md)
        [[ -n "$filter" && "$name" != "$filter" ]] && continue
        printf "%-20s %s\n" "$name" "$(count_lessons "$f")"
    done
}

cmd_create() {
    local content="$1"; shift
    local when="" because="" skill="" source_text="observed"
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --when|-w) when="$2"; shift 2 ;;
            --because|-b) because="$2"; shift 2 ;;
            --skill|-s) skill="$2"; shift 2 ;;
            --source) source_text="$2"; shift 2 ;;
            *) shift ;;
        esac
    done
    
    [[ -z "$skill" ]] && { err "Missing --skill"; exit 1; }
    [[ -z "$when" ]] && { err "Missing --when"; exit 1; }
    [[ -z "$because" ]] && { err "Missing --because"; exit 1; }
    
    local file="$LESSONS_DIR/${skill}.md"
    local today=$(date +%Y-%m-%d)
    local title=$(echo "$content" | awk '{for(i=1;i<=4&&i<=NF;i++)printf "%s ",$i}' | sed 's/ $//')
    
    if [[ ! -f "$file" ]]; then
        mkdir -p "$LESSONS_DIR"
        cat > "$file" << TMPL
---
skill: $skill
updated: $today
count: 0
---

# Lessons: $skill

## Active

## Deprecated
TMPL
    fi
    
    local tmp="$file.tmp"
    sed "/^## Active$/a\\
\\
### $title\\
- **WHEN** $when\\
- **DO** $content\\
- **BECAUSE** $because\\
- **Source:** $source_text\\
- **Learned:** $today
" "$file" > "$tmp"
    mv "$tmp" "$file"
    
    local new_count=$(count_lessons "$file")
    sed -i '' "s/^count: .*/count: $new_count/" "$file"
    sed -i '' "s/^updated: .*/updated: $today/" "$file"
    
    ok "Added lesson to $skill ($new_count total)"
    echo "File: $file"
}

case "${1:-}" in
    list) shift; cmd_list "$@" ;;
    -*)
        echo "Usage: mark lesson <content> --skill X --when \"...\" --because \"...\""
        exit 1
        ;;
    "")
        echo "Usage: mark lesson <content> --skill X --when \"...\" --because \"...\""
        echo "       mark lesson list [--skill X]"
        exit 1
        ;;
    *) cmd_create "$@" ;;
esac
