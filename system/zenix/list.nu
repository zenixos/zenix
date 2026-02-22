#!/usr/bin/env nu
# description: List available skills

use ~/zenix/lib/md.nu

# List available skills
export def main [...filter: string, --short] {
    let skills = (
        glob $"($env.ZENIX_ROOT)/*/*/SKILL.md"
        | each {|f|
            let parsed = (md parse $f)
            let name = ($parsed.dir | path basename)
            let category = ($parsed.meta | get -o category | default ($parsed.dir | path dirname | path basename))
            let desc = ($parsed.meta | get -o description | default "")
            { name: $name, category: $category, description: $desc }
        }
        | sort-by category name
    )

    let filtered = match ($filter | is-not-empty) {
        true => ($skills | where {|s| $s.name in $filter or $s.category in $filter })
        _ => $skills
    }

    match $short {
        true => ($filtered | get name | str join " ")
        _ => $filtered
    }
}
