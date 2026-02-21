#!/usr/bin/env nu
# description: Resume an existing session

const SKILL_DIR = (path self | path dirname | path dirname)
const CONFIG_FILE = (path self | path dirname | path dirname | path join "config/provider.yaml")

# Lookup session by display_id from TSV index
def session-lookup [display_id: string] {
    let index_file = ($SKILL_DIR | path join "data/sessions.tsv")

    # 1. Index lookup (instant)
    if ($index_file | path exists) {
        let matches = (open $index_file | where display_id == $display_id)
        if ($matches | is-not-empty) {
            return ($matches | last)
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
        session-index-add $display_id $session_id $framework $project
        return { display_id: $display_id, session_id: $session_id, framework: $framework, project: $project }
    }

    error make { msg: $"Session not found: ($display_id)" }
}

def session-index-add [display_id: string, session_id: string, framework: string, project: string] {
    let index_file = ($SKILL_DIR | path join "data/sessions.tsv")
    mkdir ($index_file | path dirname)
    if not ($index_file | path exists) {
        "display_id\tsession_id\tframework\tproject\n" | save $index_file
    }
    let row = ([$display_id $session_id $framework $project] | str join "\t")
    $"($row)\n" | save --append $index_file
}

def main [
    id: string                # display_id (e.g. cc-5786e756)
    prompt?: string           # prompt to send
    --yaml(-y)                # resume via YAML + direct API
    --mode(-m): string        # mode override
] {
    # Fast path: reattach to running zmx session
    if not $yaml and $mode == null and (which zmx | is-not-empty) {
        let running = try { zmx list --short | lines } catch { [] }
        if ($id in $running) {
            exec zmx attach $id
        }
    }

    # Resolve display_id → session info
    let session = (session-lookup $id)
    let project_dir = $session.project

    # cd to project dir if it exists
    if $project_dir != "" and ($project_dir | path exists) {
        cd $project_dir
    }

    if $yaml {
        if $prompt == null {
            print -e "Usage: agent resume <id> --yaml \"prompt\""
            exit 1
        }
        exec python3 ($SKILL_DIR | path join "lib/yaml-api.py") --session $session.session_id --framework $session.framework $prompt
    }

    # Delegate to agent.nu with session info
    mut args = ["--resume" $session.session_id "--project" $project_dir]
    if $mode != null { $args = ($args | append ["--mode" $mode]) }
    if $prompt != null { $args = ($args | append [$prompt]) }

    exec nu ($SKILL_DIR | path join "scripts/agent.nu") ...$args
}
