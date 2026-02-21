#!/usr/bin/env nu
# description: List available skills

export def main [...filter: string, --short] {
    let skills = (
        glob $"($env.ZENIX_ROOT)/skills/*/*/SKILL.md"
        | each {|md|
            let dir = ($md | path dirname)
            let name = ($dir | path basename)
            let category = ($dir | path dirname | path basename)
            let desc_lines = (open $md --raw | lines | where {|l| $l starts-with "description:"})
            let desc = if ($desc_lines | is-empty) {
                ""
            } else {
                $desc_lines | first | str replace -r '^description:\s*' ''
            }
            { name: $name, category: $category, description: $desc }
        }
        | sort-by category name
    )

    let filtered = if ($filter | is-not-empty) {
        $skills | where {|s| $s.name in $filter or $s.category in $filter }
    } else {
        $skills
    }

    if $short {
        $filtered | get name | str join " "
    } else {
        $filtered
    }
}
