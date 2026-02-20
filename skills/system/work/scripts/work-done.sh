#!/usr/bin/env zsh
# description: Merge work to main and cleanup
# Usage: work done ["summary"]
set -euo pipefail

source "$(dirname "$0")/../lib/buffer.sh"
source "$(dirname "$0")/../lib/workspace.sh"

# Ensure WORKSPACE is set (use PWD as fallback)
export WORKSPACE="${WORKSPACE:-$PWD}"
ws_name=$(basename "$WORKSPACE")
tag="[${ws_name}]"
summary="${1:-Merge ${tag}}"

# Validate workspace
if [[ ! "$ws_name" =~ ^[a-z]+-[a-f0-9]+$ ]]; then
    echo "Not in a workspace. Set WORKSPACE or cd to workspace." >&2
    exit 1
fi

if [ ! -d "$WORKSPACE" ]; then
    echo "Workspace not found: $WORKSPACE" >&2
    exit 1
fi

repo_root=$(cat "$WORKSPACE/.repo_root" 2>/dev/null)
if [ -z "$repo_root" ]; then
    echo "Missing .repo_root file in workspace" >&2
    exit 1
fi

change=$(cd "$WORKSPACE" && jj log -r @ --no-graph -T 'change_id.short()')
if [ -z "$change" ]; then
    echo "Could not find change ID in workspace" >&2
    exit 1
fi

echo "Merging ${change} from ${ws_name}..."

# Stay in workspace - create merge here (doesn't move default@)
cd "$WORKSPACE"

# Create merge node with main and current work
jj new main "${change}" -m "[merge] ${summary}"

# Put plate on merge's head (preserves contents)
buffer_onto @

# Move main bookmark to merge
jj bookmark set main -r @

# Update default workspace (it became stale when we rebased it from agent workspace)
cd "$repo_root"
jj workspace update-stale 2>/dev/null || true

# Cleanup workspace
ws_cleanup

cd "$repo_root" && jj log -r main --limit 1
