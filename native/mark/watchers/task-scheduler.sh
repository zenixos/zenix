#!/bin/zsh
# Hook: Layer 2 - Schedule tick, run matching tasks
set -euo pipefail
SKILL_DIR="${SKILL_DIR:-${0:A:h:h}}"
TASKS_DIR="$ZENIX_DIR/data/mark/Tasks"
source "$SKILL_DIR/lib/task-parse.sh"

STALE_MINUTES=30

# Check if current time matches "every" pattern
matches_every() {
    local pattern="$1"
    local hour=$(date +%H)
    local minute=$(date +%M)
    local dow=$(date +%u)  # 1=Mon, 7=Sun
    local dom=$(date +%d)  # day of month

    case "$pattern" in
        hour) [[ "$minute" == "00" ]] ;;
        *min) local mins="${pattern%min}"; [[ $((10#$minute % mins)) -eq 0 ]] ;;
        "day "*) local time="${pattern#day }"; [[ "$hour:$minute" == "$time" ]] ;;
        "weekday "*) local time="${pattern#weekday }"; [[ $dow -le 5 && "$hour:$minute" == "$time" ]] ;;
        "weekend "*) local time="${pattern#weekend }"; [[ $dow -ge 6 && "$hour:$minute" == "$time" ]] ;;
        "week "*)
            local rest="${pattern#week }" day="${rest%% *}" time="${rest#* }"
            local target_dow
            case "$day" in
                mon) target_dow=1 ;; tue) target_dow=2 ;; wed) target_dow=3 ;;
                thu) target_dow=4 ;; fri) target_dow=5 ;; sat) target_dow=6 ;; sun) target_dow=7 ;;
                *) return 1 ;;
            esac
            [[ $dow -eq $target_dow && "$hour:$minute" == "$time" ]]
            ;;
        "month "*)
            local rest="${pattern#month }" day="${rest%% *}" time="${rest#* }"
            [[ $((10#$dom)) -eq $((10#$day)) && "$hour:$minute" == "$time" ]]
            ;;
        *) return 1 ;;
    esac
}

matches_at() {
    local at="$1"
    local now=$(date +%Y-%m-%dT%H:%M)
    local at_normalized=$(echo "$at" | sed 's/ /T/' | cut -c1-16)
    [[ "$now" == "$at_normalized" ]]
}

is_stale() {
    local since="$1"
    [[ -z "$since" || "$since" == "null" ]] && return 1
    local since_ts=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$since" +%s 2>/dev/null || date -d "$since" +%s 2>/dev/null || echo 0)
    local now_ts=$(date +%s)
    [[ $(( (now_ts - since_ts) / 60 )) -ge $STALE_MINUTES ]]
}

run_task() {
    local file="$1"
    local id=$(task_get "$file" '.id')
    local agent=$(task_get "$file" '.agent')
    local project=$(task_get "$file" '.project')

    # Set working status
    yq -i --front-matter=process '.status = "working" | .working_since = "'"$(date +%Y-%m-%dT%H:%M:%S)"'" | .working_by = "'"${SESSION_ID:-$(hostname)}"'"' "$file"

    # Build and run agent command
    local cmd="zenix agent"
    [[ -n "$agent" && "$agent" != "null" ]] && cmd+=" --hire $agent"
    [[ -n "$project" && "$project" != "null" ]] && cmd+=" --add-dir $project"
    cmd+=" -p \"Execute task from file: $file\""

    if eval "$cmd"; then
        yq -i --front-matter=process '.status = "done" | .working_since = null | .working_by = null | .error = false' "$file"
    else
        yq -i --front-matter=process '.error = true | .error_count = (.error_count + 1)' "$file"
    fi
}

# Main: scan all schedule tasks
mkdir -p "$TASKS_DIR"
shopt -s nullglob; files=("$TASKS_DIR"/*.md); shopt -u nullglob

for file in "${files[@]}"; do
    trigger_type=$(task_get "$file" '.trigger.type')
    [[ "$trigger_type" != "schedule" ]] && continue

    status=$(task_get "$file" '.status')

    # Skip if working (unless stale)
    if [[ "$status" == "working" ]]; then
        working_since=$(task_get "$file" '.working_since')
        is_stale "$working_since" || continue
    fi

    # Skip if done
    [[ "$status" == "done" ]] && continue

    # Check time match
    at=$(task_get "$file" '.trigger.at')
    every=$(task_get "$file" '.trigger.every')

    matched=false
    [[ -n "$at" && "$at" != "null" ]] && matches_at "$at" && matched=true
    [[ -n "$every" && "$every" != "null" ]] && matches_every "$every" && matched=true

    $matched && run_task "$file" &
done

wait
