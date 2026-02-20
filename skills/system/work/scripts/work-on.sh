#!/usr/bin/env zsh
# description: Start work on a task
# Usage: work on 'task'
set -euo pipefail

source "$(dirname "$0")/../lib/buffer.sh"

task="${1:-}"
if [ -z "$task" ]; then
    echo "Usage: work on \"task description\"" >&2
    exit 1
fi

# Workspace path from env (set by spawn) or current directory
ws_path="${WORKSPACE:-$PWD}"
ws_name=$(basename "$ws_path")
tag="[${ws_name}]"

# Validate workspace name pattern
if [[ ! "$ws_name" =~ ^[a-z]+-[a-f0-9]+$ ]]; then
    echo "Not in a workspace. Set WORKSPACE or cd to workspace." >&2
    exit 1
fi

cd "$ws_path"

# Get repo_root from env (preferred) or file (fallback)
repo_root="${PROJECT:-}"
if [[ -z "$repo_root" ]]; then
    repo_root=$(cat .repo_root 2>/dev/null || echo "")
fi

if [[ -z "$repo_root" ]]; then
    echo "Cannot determine repository. Set PROJECT or create .repo_root" >&2
    exit 1
fi

# Check if workspace is active (.jj exists)
if [[ -d "$ws_path/.jj" ]]; then
    # Reuse existing workspace (stacking)
    :
else
    # Fresh start - forget stale, clean directory, create
    (cd "$repo_root" && jj workspace forget "$ws_name" 2>/dev/null) || true
    rm -rf "$ws_path" && mkdir -p "$ws_path"
    (cd "$repo_root" && jj workspace add --name "$ws_name" "$ws_path" &>/dev/null) || {
        echo "Failed to create jj workspace" >&2
        exit 1
    }
fi

# Always ensure .repo_root exists
echo "$repo_root" > "$ws_path/.repo_root"

# Check if workspace is detached (@ points to abandoned commit)
if ! jj log -r @ --no-graph -T 'change_id' &>/dev/null; then
    jj workspace update-stale &>/dev/null || true
    cd "$ws_path"
    jj new main -m "${tag} ${task}" &>/dev/null
    exit 0
fi

# Put plate on main's head (in case it drifted)
(cd "$repo_root" && buffer_onto main)

# Fetch latest from remote (start from fresh main)
(cd "$repo_root" && jj git fetch &>/dev/null) || true

# Return to workspace context
cd "$ws_path"

# Determine action based on current state
msg=$(jj log -r @ --no-graph -T 'description' 2>/dev/null || echo "")
if [[ "$msg" == "${tag}"* ]]; then
    # On own task commit: stack
    jj new -m "${tag} ${task}" &>/dev/null
else
    # On anything else (PROTECTED, merge, empty orphan): branch from main
    jj new main -m "${tag} ${task}" &>/dev/null
fi

