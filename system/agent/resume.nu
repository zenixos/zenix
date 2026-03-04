#!/usr/bin/env nu
# description: Resume an existing session

use ./lib/agent-provider.nu
use ./lib/agent-session.nu
use ./lib/claude-api.nu
use ./lib/yaml-session.nu

# Try reattach to running zmx session, fall back to normal launch
def try-reattach [s: record, id: string, prompt?: string, mode?: string, model?: string] {
    let running = try { zmx list --short | lines } catch { [] }
    match ($id in $running) {
        true => (exec zmx attach $id)
        _ => (normal-launch $s $id $prompt $mode $model)
    }
}

# Resume via YAML conversation + direct API call
def yaml-launch [s: record, prompt: string] {
    yaml-session load $s.session_id $s.framework
    | append { role: "user", content: $prompt }
    | claude-api
}

# Resume via CLI with zmx
def normal-launch [s: record, id: string, prompt?: string, mode?: string, model?: string] {
    let ctx = (agent-provider load --framework $s.framework)
    let vals = ({ resume: $s.session_id }
        | if $prompt != null { $in | insert prompt $prompt } else { $in })
    let args = (agent-provider build-args $ctx $vals --mode $mode --model $model)
    exec zmx attach $id $ctx.fw.command ...$args
}

# Resume an existing session
export def main [
    id: string                # display_id (e.g. cc-5786e756)
    prompt?: string           # prompt to send
    --yaml(-y)                # resume via YAML + direct API
    --mode(-m): string        # mode override
    --model: string           # model override
] {
    let s = (agent-session lookup $id)
    if $s.project != "" and ($s.project | path exists) { cd $s.project }

    if $yaml and $prompt == null {
        print -e "Usage: agent resume <id> --yaml \"prompt\""
        exit 1
    }

    match [$yaml (which zmx | is-not-empty)] {
        [true _] => (yaml-launch $s $prompt)
        [false true] if $mode == null and $model == null => (try-reattach $s $id $prompt $mode $model)
        _ => (normal-launch $s $id $prompt $mode $model)
    }
}
