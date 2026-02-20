# Frontmatter parser for markdown files with YAML frontmatter

parse_frontmatter() {  # file key -> value
    local file="$1" key="$2" value="" in_frontmatter=false
    while IFS= read -r line; do
        if [[ "$line" == "---" ]]; then
            $in_frontmatter && break
            in_frontmatter=true
            continue
        fi
        if $in_frontmatter && [[ "$line" =~ ^${key}:[[:space:]]*(.*)$ ]]; then
            value="${match[1]%%#*}"
            value="$(echo "$value" | xargs)"
            break
        fi
    done < "$file"
    echo "$value"
}

get_body() {  # file -> body after frontmatter
    local file="$1" in_fm=false past_fm=false body=""
    while IFS= read -r line; do
        if [[ "$line" == "---" ]]; then
            $in_fm && { past_fm=true; continue; }
            in_fm=true
            continue
        fi
        $past_fm && { [[ -n "$body" ]] && body+=$'\n'; body+="$line"; }
    done < "$file"
    echo "$body" | sed '/./,$!d'
}
