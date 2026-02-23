#!/usr/bin/env nu
# description: List all registered hooks

use ./lib/collect.nu

# Render hooks grouped by event with colors
def render-table [hooks: list] {
    use ~/zenix/lib/style.nu

    style grouped-list $hooks "event" {|h|
        let skill = ($h.skill_dir | path basename)
        let info = $"  (style label $skill)(style dim "/")($h.script)"
        let matcher = match ($h | get -o matcher) { null => "", $m => $" (style accent $"\(($m)\)")" }
        let c = (style colors)
        let timeout = match ($h | get -o timeout) { null => "", $t => $" ($c.yellow)[($t)s]($c.reset)" }
        print $"($info)($matcher)($timeout)"
        match ($h | get -o description) { null => null, $d => (print $"    ($d)") }
    }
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
