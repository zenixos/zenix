#!/usr/bin/env zsh
# buffer.sh - default@ as a plate on main's head
#
# Mental model:
# - default@ is a plate sitting on main's head
# - Contents stay on the plate (preserved during rebase)
# - When main moves, rebase plate onto new main

# Get the plate (default@ revision)
get_buffer() {
    jj workspace list 2>/dev/null | grep "^default:" | awk '{print $2}'
}

# Am I holding the plate? (is current @ the default workspace?)
is_on_buffer() {
    local current=$(jj log -r @ --no-graph -T 'change_id.short()' 2>/dev/null)
    local buffer=$(get_buffer)
    [[ -n "$buffer" && "$current" == "$buffer"* ]]
}

# Put plate on target's head (preserves contents)
# Usage: buffer_onto [target]  (default: main)
buffer_onto() {
    local target="${1:-main}"
    local buffer=$(get_buffer)
    [[ -z "$buffer" ]] && return 1

    local parent=$(jj log -r "${buffer}-" --no-graph -T 'change_id.short()' 2>/dev/null || echo "")
    local target_rev=$(jj log -r "$target" --no-graph -T 'change_id.short()' 2>/dev/null || echo "")

    if [[ "$parent" != "$target_rev" ]]; then
        jj rebase -r "$buffer" -d "$target"
    fi
}
