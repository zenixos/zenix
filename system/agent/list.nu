#!/usr/bin/env nu
# description: List sessions or interactive picker

use ./lib/session.nu
use ./resume.nu

const AGENT_DIR = (path self | path dirname)
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")

def first-line [text: string] {
    $text | lines | first | str substring 0..60
}

def load-sessions [] {
    let sessions = if ($INDEX_FILE | path exists) { open $INDEX_FILE } else { [] }
    if ($sessions | is-empty) { return [] }

    let running = if (which zmx | is-not-empty) {
        try { zmx list --short | lines } catch { [] }
    } else { [] }

    $sessions
    | each {|s| $s | upsert status (if ($s.display_id in $running) { "run" } else { "sav" }) }
    | where {|r| ($r.title | is-not-empty) or ($r.project | is-not-empty) }
    | insert _tier {|r| if $r.status == "run" { 2 } else if ($r.title | is-not-empty) { 1 } else { 0 } }
    | sort-by _tier updated --reverse
    | reject _tier
}

# Kill running sessions older than 24h
def kill-stale [sessions: list] {
    if (which zmx | is-empty) { return }
    let cutoff = (date now) - 24hr

    $sessions
    | where {|s| $s.status == "run" and ($s.updated | is-not-empty) and (($s.updated | into datetime) < $cutoff) }
    | each {|s|
        print $"killing stale: ($s.display_id)"
        try { zmx kill $s.display_id } catch { }
    }
}

# Format session as a line for fzf
def format-line [r: record] {
    let green = (ansi green)
    let dim = (ansi grey)
    let cyan = (ansi cyan)
    let nc = (ansi reset)

    let marker = if $r.status == "run" { $"($green)[run]($nc)" } else { $"($dim)[sav]($nc)" }
    let date = if ($r.updated | is-not-empty) { $"($dim)($r.updated)($nc)" } else { "" }
    let title = if ($r.title | is-not-empty) { first-line $r.title } else { "" }
    $"($marker) ($cyan)($r.display_id)($nc) ($date) ($title)"
}

# List sessions or interactive picker
export def main [
    --data(-d)    # output table for piping
] {
    # Sync index in background
    job spawn { session sync }

    let sessions = (load-sessions)

    if ($sessions | is-empty) {
        print "No sessions found. Run: agent sync"
        return
    }

    # Kill stale after merge so we know which are actually running
    kill-stale $sessions

    if $data {
        return ($sessions | each {|r|
            $r | update project ($r.project | path basename) | update title (first-line $r.title)
        } | select display_id status title project updated)
    }

    # Interactive picker
    let lines = ($sessions | each {|r| format-line $r })

    let selected = ($lines | str join "\n"
        | fzf --ansi --header="Select session" --height=~20 --reverse --no-info
              --prompt="Search: "
        | str trim
    )

    if $selected == "" { return }

    let display_id = ($selected | ansi strip | str replace --regex '.*?(\w+-[0-9a-f]{8}).*' '$1')
    resume $display_id
}
