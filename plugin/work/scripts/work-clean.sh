#!/usr/bin/env zsh
# description: Detect and clean orphan commits
# Usage: work clean [workspace-id]
#   (no args)      Auto-clean safe orphans, show remaining report
#   <workspace-id> Remove specific workspace (e.g., cc-ff36c8a0)
set -euo pipefail

source "$(dirname "$0")/../lib/workspace.sh"

ws_id="${1:-}"
repo_root=$(jj root 2>/dev/null)

# Get default@ revision to protect it
default_rev=$(jj workspace list 2>/dev/null | grep "^default:" | awk '{print $2}')
protected_revset="${default_rev:-zzzzzzzz}"  # fallback to impossible rev if not found

# Safe: empty orphan leaves without any workspace @
safe_revset="(heads(all()) & empty() & ~::bookmarks()) ~ working_copies()"
# Space: empty workspace leaves with NO description (orphaned) - exclude default@
space_revset="(heads(all()) & empty() & working_copies() & description(exact:'')) ~ $protected_revset"
# Other: orphans that are not empty leaves - exclude all workspaces
other_revset="((~::bookmarks()) ~ (heads(all()) & empty())) ~ working_copies()"

count_revset() {
    jj log -r "$1" --no-graph -T '"x"' 2>/dev/null | wc -c | tr -d '[:space:]'
}

show_revset() {
    local label="$1" revset="$2" hint="$3"
    local count=$(count_revset "$revset")
    : "${count:=0}"
    if [[ "$count" -gt 0 ]]; then
        echo "── $label ($count) ── [$hint]"
        jj log -r "$revset" --no-graph
        echo ""
    fi
}

# Handle workspace removal
if [[ -n "$ws_id" ]]; then
    ws_path="$WORKSPACE_ROOT/$ws_id"
    cd "$repo_root"
    local ws_list=$(jj workspace list 2>/dev/null)
    if echo "$ws_list" | grep -q "^${ws_id}:"; then
        WORKSPACE="$ws_path" ws_cleanup
        echo "Removed workspace: $ws_id"
    else
        echo "Workspace not found: $ws_id" >&2
        exit 1
    fi
    exit 0
fi

# Auto-clean safe orphans first
safe_count=$(count_revset "$safe_revset")
: "${safe_count:=0}"
if [[ "$safe_count" -gt 0 ]]; then
    jj abandon -r "$safe_revset" &>/dev/null
    echo "Cleaned $safe_count empty orphan(s)"
    echo ""
fi

# Count remaining categories
space_count=$(count_revset "$space_revset")
other_count=$(count_revset "$other_revset")
: "${space_count:=0}" "${other_count:=0}"

total=$((space_count + other_count))

if [[ "$total" -eq 0 ]]; then
    if [[ "$safe_count" -eq 0 ]]; then
        echo "Your work is clean"
    fi
    exit 0
fi

# Show remaining report
echo "Remaining: $total"
echo ""
show_revset "Workspace" "$space_revset" "work clean <ws-id>"
show_revset "Other" "$other_revset" "jj abandon or jj rebase"
