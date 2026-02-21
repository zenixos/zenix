#!/usr/bin/env nu
# description: List sessions or interactive picker

use ./lib/session.nu
use ./resume.nu

const AGENT_DIR = (path self | path dirname)
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")

def first-line [text: string] {
    $text | lines | first | str substring 0..40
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

# Format session as tab-separated colored line for fzf
def format-line [r: record] {
    let green = (ansi green)
    let dim = (ansi grey)
    let cyan = (ansi cyan)
    let nc = (ansi reset)

    let marker = if $r.status == "run" { $"($green)[run]($nc)" } else { $"($dim)[sav]($nc)" }
    let date = if ($r.updated | is-not-empty) { $"($dim)($r.updated)($nc)" } else { "" }
    let title = if ($r.title | is-not-empty) { first-line $r.title } else { "" }
    [$marker $"($cyan)($r.display_id)($nc)" $date $title] | str join "\t"
}

export def main [
    --data(-d)    # output table for piping
] {
    let sessions = (load-sessions)

    if ($sessions | is-empty) {
        print "No sessions found. Run: agent sync"
        return
    }

    if $data {
        return ($sessions | each {|r|
            $r | update project ($r.project | path basename) | update title (first-line $r.title)
        } | select display_id status title project updated)
    }

    # Interactive picker — fzf --nth=4 searches only title
    let lines = ($sessions | each {|r| format-line $r })

    let selected = ($lines | str join "\n"
        | fzf --ansi --delimiter='\t' --with-nth=1,2,3,4 --nth=4
              --header="Select session" --height=~20 --reverse --no-info
              --prompt="Search: "
        | str trim
    )

    if $selected == "" { return }

    let display_id = ($selected | ansi strip | split row "\t" | get 1 | str trim)
    resume $display_id
}
