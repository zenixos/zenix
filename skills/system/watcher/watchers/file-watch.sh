#!/bin/zsh
# description: Dispatch file events to skill hooks
set -euo pipefail

# Called by file-watch.yaml with changed file path
path="${1:-}"
[[ -z "$path" ]] && exit 0

# Broadcast to all skills with file-changed.sh hook
for hook in "$ZENIX_ROOT"/skills/*/*/hooks/file-changed.sh; do
    [[ -x "$hook" ]] && "$hook" "$path" &
done

wait
