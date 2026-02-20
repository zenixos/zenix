#!/bin/zsh
# Hook: Layer 2 - API event, run matching tasks
# Called by skills: mark/hooks/api-event.sh "gmail:new-email" [data]
set -euo pipefail
SKILL_DIR="${SKILL_DIR:-${0:A:h:h}}"
TASKS_DIR="$ZENIX_DIR/data/mark/Tasks"
source "$SKILL_DIR/lib/task-parse.sh"

STALE_MINUTES=30

is_stale() {
    local since="$1"
    [[ -z "$since" || "$since" == "null" ]] && return 1
    local since_ts=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$since" +%s 2>/dev/null || date -d "$since" +%s 2>/dev/null || echo 0)
    local now_ts=$(date +%s)
    [[ $(( (now_ts - since_ts) / 60 )) -ge $STALE_MINUTES ]]
}

run_task() {
    local file="$1" event_data="$2"
    local id=$(task_get "$file" '.id')
    local agent=$(task_get "$file" '.agent')
    local project=$(task_get "$file" '.project')

    yq -i --front-matter=process '.status = "working" | .working_since = "'"$(date +%Y-%m-%dT%H:%M:%S)"'" | .working_by = "'"${SESSION_ID:-$(hostname)}"'"' "$file"

    local cmd="zenix agent"
    [[ -n "$agent" && "$agent" != "null" ]] && cmd+=" --hire $agent"
    [[ -n "$project" && "$project" != "null" ]] && cmd+=" --add-dir $project"
    cmd+=" -p \"Execute task from file: $file. Event data: $event_data\""

    if eval "$cmd"; then
        yq -i --front-matter=process '.status = "done" | .working_since = null | .working_by = null | .error = false' "$file"
    else
        yq -i --front-matter=process '.error = true | .error_count = (.error_count + 1)' "$file"
    fi
}

# Main
event="${1:-}"
event_data="${2:-}"
[[ -z "$event" ]] && { echo "Usage: api-event.sh <source:event> [data]"; exit 1; }

mkdir -p "$TASKS_DIR"
shopt -s nullglob; files=("$TASKS_DIR"/*.md); shopt -u nullglob

for file in "${files[@]}"; do
    trigger_type=$(task_get "$file" '.trigger.type')
    [[ "$trigger_type" != "api" ]] && continue

    status=$(task_get "$file" '.status')

    if [[ "$status" == "working" ]]; then
        working_since=$(task_get "$file" '.working_since')
        is_stale "$working_since" || continue
    fi

    [[ "$status" == "done" ]] && continue

    source=$(task_get "$file" '.trigger.source')
    [[ "$source" == "$event" ]] && run_task "$file" "$event_data" &
done

wait
