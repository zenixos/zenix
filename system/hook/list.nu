#!/usr/bin/env nu
# description: List all registered hooks

use ./lib/hook-collect.nu

# Transform hooks into catalog format
def render-table [hooks: list] {
    use ~/zenix/lib/style.nu

    let data = ($hooks | each {|h|
        let skill = ($h.skill_dir | path basename)
        let name = $"($skill)/($h.script)"
        let tags_parts = ([$h.matcher (if $h.timeout != null { $"($h.timeout)s" } else { "" })]
            | where {|t| $t | is-not-empty })
        let tags_inner = ($tags_parts | str join ", ")
        let tags = if ($tags_parts | is-empty) { "" } else { style accent $"\(($tags_inner)\)" }
        { category: $h.event, name: $name, tags: $tags, description: $h.description }
    })
    style catalog $data
    print ""
    print (style dim "Use 'hook list --event <name>' to filter by event")
}

# List all registered hooks
export def main [
    --event(-e): string   # filter by event name (regex)
    --skill(-s): string   # filter by skill name (regex)
    --data(-d)            # output table for piping
] {
    let hooks = (hook-collect --event $event --skill $skill | sort-by event skill_dir)

    if ($hooks | is-empty) { print "No hooks found."; return }

    match $data {
        true => ($hooks | select event scope script matcher description)
        _ => (render-table $hooks)
    }
}
