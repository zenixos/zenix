#!/usr/bin/env nu
# description: List all registered hooks

use ./lib/hook-collect.nu

# List all registered hooks
export def main [
    --event(-e): string   # filter by event name (regex)
    --skill(-s): string   # filter by skill name (regex)
] {
    let hooks = (hook-collect --event $event --skill $skill | sort-by event skill_dir)

    if ($hooks | is-empty) { print "No hooks found."; return }

    $hooks | each {|h|
        let skill = ($h.skill_dir | path basename)
        { event: $h.event, script: $"($skill)/($h.script)", matcher: $h.matcher, description: $h.description }
    }
}
