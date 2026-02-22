#!/usr/bin/env nu
# description: List sessions or interactive picker

use ./lib/session.nu
use ./resume.nu

const AGENT_DIR = (path self | path dirname)
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")

# ── Data ──

def first-line [text: string] {
    $text | lines | first | str substring 0..60
}

def load-sessions [] {
    let sessions = match ($INDEX_FILE | path exists) {
        true => (try { open $INDEX_FILE } catch { [] })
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

# ── Side effects ──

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

# ── Rendering ──

def format-line [r: record] {
    let green = (ansi green)
    let dim = (ansi grey)
    let cyan = (ansi cyan)
    let nc = (ansi reset)

    let marker = match $r.status { "run" => $"($green)[run]($nc)", _ => $"($dim)[sav]($nc)" }
    let date = match ($r.updated | is-not-empty) { true => $"($dim)($r.updated)($nc)", _ => "" }
    let title = match ($r.title | is-not-empty) { true => (first-line $r.title), _ => "" }
    $"($marker) ($cyan)($r.display_id)($nc) ($date) ($title)"
}

def format-table [sessions: list] {
    $sessions | each {|r|
        $r | update project ($r.project | path basename) | update title (first-line $r.title)
    } | select display_id status title project updated
}

# ── Picker ──

def pick-session [sessions: list] {
    let selected = ($sessions
        | each {|r| format-line $r }
        | str join "\n"
        | fzf --ansi --header="Select session" --height=~20 --reverse --no-info --prompt="Search: "
        | str trim)

    if $selected == "" { return }

    let display_id = ($selected | ansi strip | str replace --regex '.*?(\w+-[0-9a-f]{8}).*' '$1')
    resume $display_id
}

# List sessions or interactive picker
export def main [
    --data(-d)    # output table for piping
] {
    job spawn { session sync }

    let sessions = (load-sessions)
    if ($sessions | is-empty) {
        print "No sessions found. Run: agent sync"
        return
    }

    kill-stale $sessions

    match $data {
        true => (format-table $sessions)
        _ => (pick-session $sessions)
    }
}
