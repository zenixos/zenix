# Simple YAML parser for flat yaml files

yaml_get() {  # file key -> value
    local file="$1" key="$2"
    grep "^${key}:" "$file" 2>/dev/null | sed "s/^${key}:[[:space:]]*//" | sed 's/[[:space:]]*$//'
}

yaml_get_array() {  # file key -> lines
    local file="$1" key="$2" in_array=false
    while IFS= read -r line; do
        if [[ "$line" =~ ^${key}: ]]; then
            [[ "$line" =~ \[.*\] ]] && { echo "$line" | sed "s/^${key}:[[:space:]]*\[//" | sed 's/\][[:space:]]*$//' | tr ',' '\n' | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//'; return; }
            in_array=true
            continue
        fi
        if $in_array; then
            [[ "$line" =~ ^[[:space:]]*-[[:space:]] ]] && echo "$line" | sed 's/^[[:space:]]*-[[:space:]]*//'
            [[ "$line" =~ ^[a-zA-Z] ]] && break
        fi
    done < "$file"
}
