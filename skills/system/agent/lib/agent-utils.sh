# Agent utilities - discovery and skills resolution

find_agent() {  # name -> path (or exit 1)
    local name="$1"
    for f in "$ZENIX_ROOT/skills"/*/*/agents/"${name}.md"; do
        [[ -f "$f" ]] && echo "$f" && return 0
    done
    return 1
}

resolve_skills() {  # skills_spec -> skill list output
    local skills_spec="$1"
    [[ -z "$skills_spec" || "$skills_spec" == "none" ]] && return
    # zsh-compatible: replace commas with spaces, then split
    local filters=(${=skills_spec//,/ })
    [[ "${filters[1]:-}" == "all" ]] && filters=()
    if [[ ${#filters[@]} -eq 0 ]]; then
        zenix list 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g'
    else
        zenix list "${filters[@]}" 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g'
    fi
}
