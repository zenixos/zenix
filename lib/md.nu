# Parse markdown with frontmatter and sections
#
# Returns a record:
#   name:     filename without extension
#   dir:      parent directory
#   meta:     frontmatter as record (or {} if none)
#   content:  full body after frontmatter (raw string)
#   sections: record keyed by header text → section content
#
# Usage:
#   use ~/zenix/lib/md.nu
#   let doc = (md parse $path)

use ./frontmatter.nu

# Extract body content after YAML frontmatter
def extract-body [raw: string] {
    if not ($raw | str starts-with "---") { return ($raw | str trim) }
    let parts = ($raw | split row "---" | skip 1)
    if ($parts | length) >= 2 {
        $parts | skip 1 | str join "---" | str trim
    } else {
        ""
    }
}

# Parse ## sections into a record
def extract-sections [content: string] {
    if not (($content | str contains "\n## ") or ($content | str starts-with "## ")) {
        return ({})
    }
    $content | split row "\n## " | skip 1 | each {|part|
        let lines = ($part | split row "\n")
        let header = ($lines | first | str trim)
        let body = ($lines | skip 1 | str join "\n" | str trim)
        { name: $header, body: $body }
    } | reduce -f ({}) {|it, acc| $acc | upsert $it.name $it.body }
}

export def parse [path: string] {
    let raw = (open $path --raw)
    let meta = (frontmatter parse $path | default ({}))
    let content = (extract-body $raw)
    let sections = (extract-sections $content)

    { name: ($path | path basename | str replace -r '\.\w+$' ''), dir: ($path | path dirname), meta: $meta, content: $content, sections: $sections }
}
