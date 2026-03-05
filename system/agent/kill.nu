#!/usr/bin/env nu
# description: Kill agent sessions

use ./list.nu

# Kill agent sessions by keyword ("stale" or fuzzy match on display_id)
export def main [
    target: string  # "stale" or fuzzy match (oc, cc, cc-1234, etc)
] {
    let cutoff = (date now) - 24hr
    let to_kill = list | where {|s| match $target {
        "stale" => ($s.status == "run" and (($s.updated | default "" | into datetime) < $cutoff))
        _ => ($s.display_id | str contains $target)
    }}

    if ($to_kill | is-empty) {
        print -e $"No sessions match: ($target)"
        return
    }

    for s in $to_kill {
        print -e $"Killing: ($s.display_id)"
        try { zmx kill $s.display_id } catch { }
    }

    print -e $"Killed ($to_kill | length) session\(s\)"
}
