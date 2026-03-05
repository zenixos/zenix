#!/usr/bin/env nu
# description: Start or resume agent session

use ./lib/agent-provider.nu
use ./lib/agent-session.nu

# Start or resume agent session
export def main [
    prompt: string = ""       # prompt to send (omit for interactive)
    --mode(-m): string        # mode preset (bypass, auto, once, readonly)
    --model: string           # model alias (opus, sonnet, haiku)
    --framework: string       # framework name (default: from config)
    --system-prompt: string   # prepend to system prompt
] {
    let ctx = (agent-provider load --framework $framework)

    # Read from hook env vars, fallback to minimal defaults
    let session_id = ($env.session_id? | default (uuidgen | str trim | str downcase))
    let display_id = $"($ctx.fw.prefix)-($session_id | str substring 0..7)"
    let project = ($env.project? | default (try { git rev-parse --show-toplevel | str trim } catch { pwd }))
    let add_dir = ($env.add_dir? | default ($env.HOME | path join ".workspace"))
    let workspace = ($add_dir | path join $display_id)
    
    mkdir $workspace
    agent-session add $display_id $session_id $ctx.fw_name $project
    
    # cd to workspace so opencode records it as directory (for session matching)
    cd $workspace

    let system_context = $"# Session Info
display_id: ($display_id)
session_id: ($session_id)
workspace: ($workspace)
project: ($project)"

    let sys_prompt = [$system_context $system_prompt] | compact | str join "\n\n"

    let vals = ({ session_id: $session_id, prompt: $prompt }
        | if $add_dir != null { $in | insert add_dir $add_dir } else { $in }
        | if ($sys_prompt | is-not-empty) { $in | insert system_prompt $sys_prompt } else { $in })
    
    let args = (agent-provider build-args $ctx $vals --mode $mode --model $model)
    exec zmx attach $display_id $ctx.fw.command ...$args
}
