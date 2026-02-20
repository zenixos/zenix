#!/usr/bin/env nu
# description: Interactive session picker

const SKILL_DIR = (path self | path dirname | path dirname)
const CONFIG_FILE = (path self | path dirname | path dirname | path join "config/provider.yaml")

def main [] {
    let config = (open $CONFIG_FILE)
    let memory_base = ($env | get -o ZENIX_DATA | default ($env.HOME | path join ".zenix/data")) | path join "memory/sessions"

    # Gather running zmx sessions
    let running = if (which zmx | is-not-empty) {
        try {
            zmx list --short | lines | each {|name| { id: $name, date: "(running)", summary: "" } }
        } catch {
            []
        }
    } else {
        []
    }

    # Gather saved sessions from YAML memory
    let saved = if ($memory_base | path exists) {
        glob $"($memory_base)/**/*.yaml"
        | each {|f|
            let session = (open $f)
            let uuid = ($f | path basename | str replace ".yaml" "")
            let fw = ($f | path dirname | path basename)
            let prefix = ($config.frameworks | get -o $fw | get -o prefix | default "cc")
            let display_id = $"($prefix)-($uuid | str substring 0..8)"
            let summary = ($session | get -o summary | default "(no summary)" | str substring 0..60)
            let date = ($session | get -o created | default "" | into string | str substring 0..10)
            { id: $display_id, date: $date, summary: $summary }
        }
    } else {
        []
    }

    let all = ($running | append $saved | sort-by date --reverse)

    if ($all | is-empty) {
        print "No sessions found."
        return
    }

    # Format for fzf: tab-separated
    let lines = ($all | each {|r| [$r.id $r.date $r.summary] | str join "\t" } | str join "\n")

    let selection = ($lines | fzf --delimiter='\t' --with-nth=1,2,3 --header='Select session' --preview-window=hidden | str trim)

    if $selection == "" { return }

    let selected_id = ($selection | split row "\t" | first)
    exec nu ($SKILL_DIR | path join "scripts/agent-resume.nu") $selected_id
}
