#!/usr/bin/env zsh
# workspace.sh - Workspace management utilities

WORKSPACE_ROOT="${WORKSPACE_ROOT:-$HOME/.workspace}"

# ─────────────────────────────────────────────────────────────
# ws_cleanup - Forget jj workspace and clear directory
# Uses: WORKSPACE (required)
# Assumes: caller has cd'd to repo root
# ─────────────────────────────────────────────────────────────
ws_cleanup() {
    local ws_path="${WORKSPACE:?WORKSPACE not set}"
    local ws_name=$(basename "$ws_path")

    jj workspace forget "$ws_name" 2>/dev/null && echo "Forgot workspace: $ws_name"
    rm -rf "$ws_path"/.jj "$ws_path"/* "$ws_path"/.[!.]* 2>/dev/null || true
}

# ─────────────────────────────────────────────────────────────
# ws_cleanup_stale - Clean all stale workspaces (no .repo_root)
# Usage: ws_cleanup_stale
# ─────────────────────────────────────────────────────────────
ws_cleanup_stale() {
    local count=0

    for ws_path in "$WORKSPACE_ROOT"/cc-*; do
        [[ -d "$ws_path" ]] || continue
        local ws_name=$(basename "$ws_path")

        # Skip if has .repo_root (active workspace)
        [[ -f "$ws_path/.repo_root" ]] && continue

        # Try to forget from any repo that might have it
        for repo in ~/.zenix ~/Codes/*; do
            [[ -d "$repo/.jj" ]] || continue
            if jj -R "$repo" workspace forget "$ws_name" 2>/dev/null; then
                echo "Forgot stale: $ws_name (from $repo)"
                ((count++))
            fi
        done
    done

    echo "Cleaned $count stale workspaces"
}
