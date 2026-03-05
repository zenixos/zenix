#!/usr/bin/env nu
# description: Interactive session picker via fzf

use ./list.nu
use ./resume.nu

def format-line [r: record] {
    use lib/style.nu

    let marker = match $r.status { "run" => (style ok "[run]"), _ => (style dim "[sav]") }
    let date = match ($r.updated | is-not-empty) { true => (style dim $r.updated), _ => "" }
    let title = $r.title | default ""
    $"($marker) (style highlight $r.display_id) ($date) ($title)"
}

def kill-stale [sessions: list] {
    if (which zmx | is-empty) { return }
    let cutoff = (date now) - 24hr

    $sessions
    | where {|s| $s.status == "run" and ($s.updated | is-not-empty) and (($s.updated | into datetime) < $cutoff) }
    | each {|s|
        print -e $"killing stale: ($s.display_id)"
        try { zmx kill $s.display_id } catch { }
    }
}

# Interactive session picker via fzf
export def main [] {
    let sessions = (list)
    if ($sessions | is-empty) {
        print -e "No sessions found."
        return
    }

    kill-stale $sessions

    let count = ($sessions | length)
    let selected = ($sessions
        | each {|r| format-line $r }
        | str join "\n"
        | fzf --ansi --nth=5.. --header=$"($count) sessions" --height=20 --reverse --no-info --prompt="search: "
        | str trim)

    if $selected == "" { return }

    let display_id = ($selected | ansi strip | str replace --regex '.*?(\w+-[0-9a-f]{8}).*' '$1')
    resume $display_id
}
