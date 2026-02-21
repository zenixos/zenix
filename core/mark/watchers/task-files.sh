#!/bin/zsh
# Hook: Layer 1 - Task file changed, register/unregister triggers
set -euo pipefail
SKILL_DIR="${SKILL_DIR:-${0:A:h:h}}"
source "$SKILL_DIR/lib/task-parse.sh"

file="${1:-}"
[[ -z "$file" || ! -f "$file" ]] && exit 0

id=$(task_get "$file" '.id')
trigger_type=$(task_get "$file" '.trigger.type')

case "$trigger_type" in
    file)
        # Register file watch with Layer 2
        watch=$(task_get "$file" '.trigger.watch')
        [[ -n "$watch" && "$watch" != "null" ]] && {
            watch_dir=$(dirname "${watch/#\~/$HOME}")
            "$ZENIX_ROOT/skills/system/watcher/scripts/watcher-add.sh" "$watch_dir" 2>/dev/null || true
        }
        ;;
    schedule)
        # Schedule triggers are handled by task-scheduler.yaml cron
        # No registration needed - schedule-tick.sh scans all tasks
        ;;
    api)
        # API triggers are called directly by skills
        # No registration needed - api-event.sh scans all tasks
        ;;
    manual|*)
        # No trigger registration needed
        ;;
esac
