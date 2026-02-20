#!/bin/zsh
# yq-based frontmatter parser for task.md files

task_get() {
    local file="$1" path="$2"
    yq --front-matter=extract "$path" "$file" 2>/dev/null | grep -v '^null$' || true
}

task_get_array() {
    local file="$1" path="$2"
    yq --front-matter=extract "$path | .[]?" "$file" 2>/dev/null || true
}

task_set() {
    local file="$1" path="$2" value="$3"
    local tmp=$(mktemp)
    yq --front-matter=process "$path = \"$value\"" "$file" > "$tmp" && mv "$tmp" "$file"
}

# Examples:
# task_get task.md '.id'
# task_get task.md '.trigger.type'
# task_get task.md '.trigger.watch'
# task_get_array task.md '.trigger.events'
# task_set task.md '.status' 'working'
