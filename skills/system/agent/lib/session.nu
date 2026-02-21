#!/usr/bin/env nu
# description: Session index operations
#
# Subcommands:
#   session.nu add <display_id> <session_id> <framework> <project>
#   session.nu lookup <display_id>
#
# Index file: data/sessions.tsv (with header row)
# Columns: display_id, session_id, framework, project

const SKILL_DIR = (path self | path dirname | path dirname)
const CONFIG_FILE = (path self | path dirname | path dirname | path join "config/provider.yaml")

def index-file [] {
    $SKILL_DIR | path join "data/sessions.tsv"
}

def "main add" [display_id: string, session_id: string, framework: string, project: string] {
    let f = (index-file)
    mkdir ($f | path dirname)
    if not ($f | path exists) {
        "display_id\tsession_id\tframework\tproject\n" | save $f
    }
    let row = ([$display_id $session_id $framework $project] | str join "\t")
    $"($row)\n" | save --append $f
}

def "main lookup" [display_id: string] {
    let f = (index-file)

    # 1. Index lookup (instant)
    if ($f | path exists) {
        let matches = (open $f | where display_id == $display_id)
        if ($matches | is-not-empty) {
            return ($matches | last | to nuon)
        }
    }

    # 2. Fallback: scan workspace project dirs
    let pattern = $"($env.HOME)/.claude/projects/*--workspace-*($display_id)*"
    let proj_dirs = (glob $pattern)

    for proj_dir in $proj_dirs {
        let jsonl_files = (glob $"($proj_dir)/*.jsonl")
        if ($jsonl_files | is-empty) { continue }

        let jsonl_file = ($jsonl_files | first)
        let session_id = ($jsonl_file | path basename | str replace ".jsonl" "")
        let prefix = ($display_id | split row "-" | first)

        # Reverse-lookup framework from prefix
        let config = (open $CONFIG_FILE)
        let framework = ($config.frameworks
            | reject default
            | transpose name fw
            | where {|r| ($r.fw | get -o prefix) == $prefix }
            | get -o 0
            | get -o name
            | default "claude-code")

        let ws_dir = ($env.HOME | path join $".workspace/($display_id)")
        let project = if ($ws_dir | path join ".repo_root" | path exists) {
            open ($ws_dir | path join ".repo_root") | str trim
        } else {
            ""
        }

        # Cache in index for next time
        main add $display_id $session_id $framework $project

        return ({ display_id: $display_id, session_id: $session_id, framework: $framework, project: $project } | to nuon)
    }

    error make { msg: $"Session not found: ($display_id)" }
}

def main [] {
    print "Usage: session.nu <add|lookup> ..."
}
