# Parse markdown with frontmatter and sections
#
# Returns a record:
#   meta:     frontmatter as record (or {} if none)
#   content:  full body after frontmatter (raw string)
#   sections: record keyed by header text → section content
#
# Usage:
#   use ~/zenix/lib/md.nu
#   let doc = (md parse $path)

export def parse [path: string] {
    let raw = (open $path --raw)

    # Parse frontmatter
    let has_frontmatter = ($raw | str starts-with "---")
    let meta = if $has_frontmatter {
        let parts = ($raw | split row "---" | skip 1)
        if ($parts | is-not-empty) {
            $parts | first | str trim | from yaml
        } else {
            {}
        }
    } else {
        {}
    }

    # Extract body (everything after second ---)
    let content = if $has_frontmatter {
        let parts = ($raw | split row "---" | skip 1)
        if ($parts | length) >= 2 {
            $parts | skip 1 | str join "---" | str trim
        } else {
            ""
        }
    } else {
        $raw | str trim
    }

    # Parse sections by ## headers
    let sections = if ($content | str contains "\n## ") or ($content | str starts-with "## ") {
        let parts = ($content | split row "\n## ")
        # First part is content before any ## header (intro text)
        $parts | skip 1 | each {|part|
            let lines = ($part | split row "\n")
            let header = ($lines | first | str trim)
            let body = ($lines | skip 1 | str join "\n" | str trim)
            { name: $header, body: $body }
        } | reduce -f {} {|it, acc|
            $acc | upsert $it.name $it.body
        }
    } else {
        {}
    }

    let dir = ($path | path dirname)
    let name = ($path | path basename | str replace -r '\.\w+$' '')

    { name: $name, dir: $dir, meta: $meta, content: $content, sections: $sections }
}
