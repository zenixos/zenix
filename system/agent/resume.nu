#!/usr/bin/env nu
# description: Resume an existing session

use ./lib/agent-provider.nu
use ./lib/agent-session.nu

# Resume an existing session
export def main [
    id: string                # display_id (e.g. cc-5786e756)
    prompt?: string           # prompt to send
    --mode(-m): string        # mode override
    --model: string           # model override
] {
    let s = (agent-session lookup $id)
    if $s.project != "" and ($s.project | path exists) { cd $s.project }

    let running = try { zmx list --short | lines } catch { [] }
    
    if $id in $running {
        exec zmx attach $id
    } else {
        let ctx = (agent-provider load --framework $s.framework)
        let vals = ({ resume: $s.session_id }
            | if $prompt != null { $in | insert prompt $prompt } else { $in })
        let args = (agent-provider build-args $ctx $vals --mode $mode --model $model)
        exec zmx attach $id $ctx.fw.command ...$args
    }
}
