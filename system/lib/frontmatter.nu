# Parse frontmatter from any file
#
# Detects format by file type:
#   .md  → YAML between --- fences
#   .sh/.nu/other → # key: value comment headers
#
# Returns a record of key-value pairs, or null if no frontmatter found.
# YAML frontmatter preserves types (lists, ints, booleans).
# Comment frontmatter values are always strings.

# Parse YAML frontmatter from markdown
def parse-yaml [raw: string] {
    if not ($raw | str starts-with "---") { return null }
    let parts = ($raw | split row "---" | skip 1)
    if ($parts | is-empty) { return null }
    let meta = ($parts | first | str trim)
    if ($meta | is-empty) { return null }
    $meta | from yaml
}

# Parse comment frontmatter from scripts
def parse-comments [raw: string] {
    let lines = ($raw | lines
        | skip while {|l| $l | str starts-with "#!" }
        | take while {|l| $l | str starts-with "# " })

    if ($lines | is-empty) { return null }

    $lines | each {|l|
        let content = ($l | str replace "# " "")
        let idx = ($content | str index-of ":")
        if $idx < 0 { return null }
        { key: ($content | str substring 0..<$idx | str trim), value: ($content | str substring ($idx + 1).. | str trim) }
    }
    | where {|r| $r != null }
    | where {|r| ($r.key | is-not-empty) and ($r.value | is-not-empty) }
    | reduce -f ({}) {|r, acc| $acc | insert $r.key $r.value }
}

# Parse frontmatter from a file (auto-detects format)
export def parse [file: string] {
    let raw = (open $file --raw)
    let ext = ($file | path parse | get extension)
    match $ext {
        "md" => (parse-yaml $raw)
        _ => (parse-comments $raw)
    }
}

# Get a field as a list (handles both YAML lists and comma-separated strings)
export def get-list [meta: record, key: string] {
    let val = ($meta | get -o $key | default null)
    if $val == null { return [] }
    if ($val | describe | str starts-with "list") { $val } else { $val | split row "," | str trim }
}
