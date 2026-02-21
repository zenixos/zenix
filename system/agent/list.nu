#!/usr/bin/env nu
# description: Interactive session picker

use ./lib/config.nu
use ./resume.nu

const AGENT_DIR = (path self | path dirname)
const INDEX_FILE = ($AGENT_DIR | path join "data/sessions.tsv")

def get-title [session_id: string, session_dir: string] {
    let pattern = $"($session_dir | path expand)/**/($session_id).jsonl"
    let files = (glob $pattern)
    if ($files | is-empty) { return "" }
    let lines = (open ($files | first) | lines | take 20)
    let user_line = ($lines | where {|l| $l | str contains '"role":"user"'} | first)
    if ($user_line | is-empty) { return "" }
    try {
        $user_line | from json | get content | str substring 0..60
    } catch { "" }
}

export def main [] {
    if not ($INDEX_FILE | path exists) {
        print "No sessions found. Run: agent sync"
        return
    }

    let ctx = (config load)
    let sessions = (open $INDEX_FILE)

    if ($sessions | is-empty) {
        print "No sessions found."
        return
    }

    # Running zmx sessions
    let running = if (which zmx | is-not-empty) {
        try { zmx list --short | lines } catch { [] }
    } else { [] }

    let session_dir = ($ctx.config.frameworks | get $ctx.fw_name | get -o session_dir | default "")

    # Enrich with status + title
    let enriched = ($sessions
        | each {|r|
            let status = if ($r.display_id in $running) { "(running)" } else { "" }
            let title = if $session_dir != "" {
                get-title $r.session_id $session_dir
            } else { "" }
            $r | insert status $status | insert title $title
        }
        | sort-by display_id --reverse
    )

    # fzf picker
    let lines = ($enriched
        | each {|r| [$r.display_id $r.status $r.title] | str join "\t" }
        | str join "\n"
    )

    let selection = ($lines
        | fzf --delimiter='\t' --with-nth=1,2,3 --header='Select session' --preview-window=hidden
        | str trim
    )

    if $selection == "" { return }

    let selected_id = ($selection | split row "\t" | first)
    resume $selected_id
}
