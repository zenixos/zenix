#!/usr/bin/env nu
# description: Resume an existing session

const SKILL_DIR = (path self | path dirname | path dirname)
const SESSION_LIB = (path self | path dirname | path dirname | path join "lib/session.nu")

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
    let session = (nu $SESSION_LIB lookup $id | from nuon)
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
