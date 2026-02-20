#!/usr/bin/env zsh
#
# session-index.sh - Display ID ↔ session ID mapping
#
# Index file: $AGENT_DIR/data/sessions.tsv
# Format: display_id\tsession_id\tframework\tproject_dir
#

_SESSION_INDEX="$AGENT_DIR/data/sessions.tsv"

# Add a mapping to the index
# Usage: session_index_add cc-5d826350 <uuid> claude-code /path/to/project
session_index_add() {
    local display_id="$1" session_id="$2" framework="$3" project_dir="${4:-}"
    mkdir -p "$(dirname "$_SESSION_INDEX")"
    printf '%s\t%s\t%s\t%s\n' "$display_id" "$session_id" "$framework" "$project_dir" >> "$_SESSION_INDEX"
}

# Lookup by display ID
# Returns: display_id\tsession_id\tframework\tproject_dir
session_index_lookup() {
    local display_id="$1"
    [[ -f "$_SESSION_INDEX" ]] || return 1
    grep "^${display_id}	" "$_SESSION_INDEX" | tail -1
}

# Rebuild index from all ~/.claude/projects/ sessions
session_index_rebuild() {
    mkdir -p "$(dirname "$_SESSION_INDEX")"
    local tmp=$(mktemp)
    local default_prefix=$(fw_config "$(fw_default)" "workspace_prefix" "cc")
    local proj_dir jsonl_file session_id display_id project

    for proj_dir in "$HOME/.claude/projects/"*(N); do
        [[ ! -d "$proj_dir" ]] && continue
        local -a jsonl_files=("$proj_dir"/*.jsonl(N))
        [[ ${#jsonl_files[@]} -eq 0 ]] && continue

        for jsonl_file in "${jsonl_files[@]}"; do
            session_id=$(basename "$jsonl_file" .jsonl)

            # Workspace dir → display_id from dir name
            if [[ "${proj_dir##*/}" == *--workspace-* ]]; then
                display_id="${proj_dir##*--workspace-}"
            else
                # Non-workspace → derive display_id from session UUID
                display_id="${default_prefix}-${session_id:0:8}"
            fi

            # Project from .repo_root or empty
            local ws_dir="$HOME/.workspace/$display_id"
            project=""
            [[ -f "$ws_dir/.repo_root" ]] && project=$(cat "$ws_dir/.repo_root")

            printf '%s\t%s\t%s\t%s\n' "$display_id" "$session_id" "claude-code" "$project"
        done
    done > "$tmp"

    mv "$tmp" "$_SESSION_INDEX"
    echo "Indexed $(wc -l < "$_SESSION_INDEX" | xargs) sessions"
}
