#!/usr/bin/env nu
# description: List agent sessions
# output: nuon

use ./lib/agent-config.nu
use ./lib/agent-session.nu

def first-line [text: string] {
    $text | lines | first | default "" | str substring 0..60
}

def load-sessions [] {
    let sessions = match ($agent_config.INDEX_FILE | path exists) {
        true => (try { open $agent_config.INDEX_FILE } catch { [] })
        _ => []
    }
    if ($sessions | is-empty) { return [] }

    let running = match (which zmx | is-not-empty) {
        true => (try { zmx list --short | lines } catch { [] })
        _ => []
    }

    $sessions
    | each {|s| $s | upsert status (match ($s.display_id in $running) { true => "run", _ => "sav" }) }
    | where {|r| ($r.title | is-not-empty) or ($r.project | is-not-empty) }
    | insert _tier {|r| match [$r.status ($r.title | is-not-empty)] { ["run" _] => 2, [_ true] => 1, _ => 0 } }
    | sort-by _tier updated --reverse
    | reject _tier
}

# List agent sessions
export def main [] {
    job spawn { agent-session sync }

    load-sessions | each {|r|
        $r | update project ($r.project | path basename) | update title (first-line $r.title)
    } | select display_id status title project updated
}
