#!/usr/bin/env zsh
# PostToolUse: Sync jj workspace after file edits
# Triggers jj to snapshot working copy changes
set -eo pipefail

FILE_PATH=$(cat | jq -r '.tool_input.file_path // empty')
[[ -n "$FILE_PATH" ]] || exit 0

cd "$(dirname "$FILE_PATH")" 2>/dev/null || exit 0

JJ_ROOT=$(jj root 2>/dev/null) || exit 0

# Only sync workspaces, not main repo
[[ -f "$JJ_ROOT/.jj/repo" ]] || exit 0

jj st >/dev/null 2>&1 || true
