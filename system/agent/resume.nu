#!/usr/bin/env nu
# description: Resume an existing session

use ./lib/config.nu
use ./lib/session.nu
use ./lib/claude-api.nu
use ./lib/yaml-session.nu

# Resume an existing session
export def main [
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

    let s = (session lookup $id)

    if $s.project != "" and ($s.project | path exists) {
        cd $s.project
    }

    if $yaml {
        if $prompt == null {
            print -e "Usage: agent resume <id> --yaml \"prompt\""
            exit 1
        }
        let messages = (yaml-session load $s.session_id $s.framework
            | append { role: "user", content: $prompt })
        claude-api $messages
        return
    }

    let ctx = (config load --framework $s.framework)

    mut vals = { resume: $s.session_id }
    if $prompt != null { $vals = ($vals | insert prompt $prompt) }

    let args = (config build-args $ctx $vals --mode $mode)
    exec zmx attach $id $ctx.command ...$args
}
