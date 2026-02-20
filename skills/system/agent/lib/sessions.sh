#!/usr/bin/env zsh
#
# sessions.sh - Session lookup
#
# Functions:
#   find_session <display_id>   Find session by display ID (e.g. cc-5786e756)
#
# Returns: display_id\tsession_id\tframework\tproject_dir
#

source "${0:A:h}/session-index.sh"

# Find session by display ID
# Fast path: index lookup. Fallback: workspace dir scan.
find_session() {
    local display_id="$1"

    # 1. Index lookup (instant)
    local entry
    entry=$(session_index_lookup "$display_id")
    if [[ -n "$entry" ]]; then
        echo "$entry"
        return 0
    fi

    # 2. Fallback: scan workspace project dirs by display_id in dir name
    for proj_dir in "$HOME/.claude/projects/"*--workspace-*"${display_id}"*(N); do
        [[ ! -d "$proj_dir" ]] && continue
        local -a jsonl_files=("$proj_dir"/*.jsonl(N))
        [[ ${#jsonl_files[@]} -eq 0 ]] && continue
        local jsonl_file="${jsonl_files[1]}"
        local session_id=$(basename "$jsonl_file" .jsonl)
        local prefix="${display_id%%-*}"
        local framework=$(fw_from_prefix "$prefix")
        framework="${framework:-claude-code}"
        local ws_dir="$HOME/.workspace/$display_id"
        local project=""
        [[ -f "$ws_dir/.repo_root" ]] && project=$(cat "$ws_dir/.repo_root")
        # Add to index for next time
        session_index_add "$display_id" "$session_id" "$framework" "$project"
        printf '%s\t%s\t%s\t%s\n' "$display_id" "$session_id" "$framework" "$project"
        return 0
    done

    return 1
}
