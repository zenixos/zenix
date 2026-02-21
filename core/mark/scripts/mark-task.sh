#!/bin/zsh
# description: Manage tasks (create, list)
set -euo pipefail
SKILL_DIR="${SKILL_DIR:-${0:A:h:h}}"
TASKS_DIR="$ZENIX_DIR/data/mark/Tasks"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"
source "$SKILL_DIR/lib/task-parse.sh"

gen_id() {
    uuidgen 2>/dev/null | tr '[:upper:]' '[:lower:]' | cut -c1-8 || \
    cat /proc/sys/kernel/random/uuid 2>/dev/null | cut -c1-8 || \
    date +%s | md5sum | cut -c1-8
}

status_icon() {
    case "$1" in
        pending) echo "○" ;;
        working) echo "◐" ;;
        done) echo "●" ;;
        *) echo "?" ;;
    esac
}

cmd_list() {
    mkdir -p "$TASKS_DIR"
    shopt -s nullglob; local files=("$TASKS_DIR"/*.md); shopt -u nullglob
    [[ ${#files[@]} -eq 0 ]] && { echo "No tasks."; return 0; }

    printf "%-10s %-10s %-12s %s\n" "ID" "STATUS" "TRIGGER" "TITLE"
    printf "%s\n" "──────────────────────────────────────────────────────"
    for f in "${files[@]}"; do
        local id=$(task_get "$f" '.id')
        local status=$(task_get "$f" '.status')
        local title=$(task_get "$f" '.title')
        local trigger=$(task_get "$f" '.trigger.type')
        : "${status:=pending}"; : "${trigger:=manual}"
        printf "%-10s %s %-8s %-12s %s\n" "$id" "$(status_icon "$status")" "$status" "$trigger" "$title"
    done
}

cmd_create() {
    local title="$1"; shift
    local project="" agent="" trigger_type="manual" trigger_at="" trigger_every="" trigger_watch="" trigger_source=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --project|-p) project="$2"; shift 2 ;;
            --agent|-a) agent="$2"; shift 2 ;;
            --trigger|-t) trigger_type="$2"; shift 2 ;;
            --at) trigger_at="$2"; shift 2 ;;
            --every) trigger_every="$2"; shift 2 ;;
            --watch) trigger_watch="$2"; shift 2 ;;
            --source) trigger_source="$2"; shift 2 ;;
            *) shift ;;
        esac
    done

    mkdir -p "$TASKS_DIR"
    local id=$(gen_id)
    local slug=$(echo "$title" | tr '[:upper:]' '[:lower:]' | tr ' ' '-' | tr -cd 'a-z0-9-' | head -c 30)
    local file="$TASKS_DIR/${id}-${slug}.md"
    local today=$(date +%Y-%m-%d)

    # Build trigger block
    local trigger_block="trigger:\n  type: $trigger_type"
    [[ -n "$trigger_at" ]] && trigger_block+="\n  at: \"$trigger_at\""
    [[ -n "$trigger_every" ]] && trigger_block+="\n  every: \"$trigger_every\""
    [[ -n "$trigger_watch" ]] && trigger_block+="\n  watch: \"$trigger_watch\""
    [[ -n "$trigger_source" ]] && trigger_block+="\n  source: \"$trigger_source\""

    cat > "$file" << EOF
---
id: "$id"
title: "$title"
status: pending
${agent:+agent: "$agent"}
${project:+project: "$project"}
$(echo -e "$trigger_block")
working_since:
working_by:
error: false
error_count: 0
created: $today
updated: $today
---

## Idea


## Done

- [ ]

## Progress


## Feedback

EOF

    ok "Created task $id: $title"
    echo "File: $file"
    # Layer 1 watcher will detect this file and register triggers
}

case "${1:-}" in
    list) shift; cmd_list "$@" ;;
    -h|--help|"")
        echo "Usage: mark task <title> [options]"
        echo "       mark task list"
        echo ""
        echo "Options:"
        echo "  --project, -p    Work directory"
        echo "  --agent, -a      Agent to use"
        echo "  --trigger, -t    Trigger type: manual|schedule|file|api"
        echo "  --at             Schedule: ISO datetime"
        echo "  --every          Schedule: recurring pattern"
        echo "  --watch          File: glob pattern"
        echo "  --source         API: source:event"
        exit 0
        ;;
    -*) err "Unknown option: $1"; exit 1 ;;
    *) cmd_create "$@" ;;
esac
