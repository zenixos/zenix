#!/usr/bin/env nu
# description: Start or resume agent session

use ./lib/agent-provider.nu
use ./lib/agent-session.nu

# Start or resume agent session
export def main [
    prompt?: string           # prompt to send (omit for interactive)
    --mode(-m): string        # mode preset (bypass, auto, once, readonly)
    --model: string           # model alias (opus, sonnet, haiku)
    --framework: string       # framework name (default: from config)
    --system-prompt: string   # prepend to system prompt
] {
    if $prompt == null { exec claude }

    let ctx = (agent-provider load --framework $framework)

    let session_id = (uuidgen | str trim | str downcase)
    let display_id = $"($ctx.prefix)-($session_id | str substring 0..7)"
    let workspace = ($env.HOME | path join $".workspace/($display_id)")
    let project = (try { git rev-parse --show-toplevel | str trim } catch { pwd })
    mkdir $workspace
    agent-session add $display_id $session_id $ctx.fw_name $project

    let context = ([
        "# Session Info"
        $"display_id: ($display_id)"
        $"session_id: ($session_id)"
        $"workspace: ($workspace)"
        $"project: ($project)"
    ] | str join "\n")

    let add_dir = ($env.HOME | path join ".workspace")
    let sys_prompt = match $system_prompt { null => $context, _ => $"($context)\n\n($system_prompt)" }

    let vals = ({ session_id: $session_id, add_dir: $add_dir, system_prompt: $sys_prompt, prompt: $prompt }
        | match $model { null => $in, _ => ($in | insert model (agent-provider resolve-model $ctx $model)) })

    let args = (agent-provider build-args $ctx $vals --mode $mode)
    exec zmx attach $display_id $ctx.command ...$args
}
