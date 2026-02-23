#!/usr/bin/env nu
# description: List all registered hooks

use ./lib/collect.nu

# Transform hooks into catalog format
def render-table [hooks: list] {
    use ~/zenix/lib/style.nu

    let data = ($hooks | each {|h|
        let skill = ($h.skill_dir | path basename)
        let name = $"($skill)/($h.script)"
        let matcher = ($h | get -o matcher | default "")
        let timeout = ($h | get -o timeout)
        let tags_parts = ([$matcher (if $timeout != null { $"($timeout)s" } else { "" })]
            | where {|t| $t | is-not-empty })
        let tags_inner = ($tags_parts | str join ", ")
        let tags = if ($tags_parts | is-empty) { "" } else { style accent $"\(($tags_inner)\)" }
        let desc = ($h | get -o description | default "")
        { category: $h.event, name: $name, tags: $tags, description: $desc }
    })
    style catalog $data
    print ""
    print (style dim "Use 'hook list --event <name>' to filter by event")
}

# List all registered hooks
export def main [
    --event(-e): string   # filter by event name (regex)
    --skill(-s): string   # filter by skill name (regex)
    --json                # output as JSON
] {
    let hooks = (collect
        | if $event != null { where {|h| $h.event =~ $event } } else { $in }
        | if $skill != null { where {|h| ($h.skill_dir | path basename) =~ $skill } } else { $in }
        | sort-by event skill_dir)

    if ($hooks | is-empty) { print "No hooks found."; return }

    match $json {
        true => ($hooks | to json -i 2)
        _ => (render-table $hooks)
    }
}
