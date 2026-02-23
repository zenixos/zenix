#!/usr/bin/env nu
# description: List all registered hooks

use ./lib/collect.nu

# Render hooks grouped by event with colors
def render-table [hooks: list] {
    let blue = (ansi blue)
    let green = (ansi green)
    let grey = (ansi grey)
    let yellow = (ansi yellow)
    let reset = (ansi reset)

    let events = ($hooks | group-by event | transpose event entries)
    $events | each {|g|
        print $"\n($blue)[($g.event)]($reset)"
        $g.entries | each {|h|
            let skill = ($h.skill_dir | path basename)
            let info = $"  ($green)($skill)($reset)($grey)/($reset)($h.script)"
            let purple = (ansi magenta)
            let matcher = match ($h | get -o matcher) { null => "", $m => $" ($purple)\(($m)\)($reset)" }
            let timeout = match ($h | get -o timeout) { null => "", $t => $" ($yellow)[($t)s]($reset)" }
            print $"($info)($matcher)($timeout)"
            match ($h | get -o description) { null => null, $d => (print $"    ($d)") }
        }
    }
    print ""
    print $"($grey)Use 'hook list --event <name>' to filter by event($reset)"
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
