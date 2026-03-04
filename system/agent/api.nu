#!/usr/bin/env nu
# description: Direct API call bypassing framework CLI

use ./lib/agent-provider.nu
use ./lib/yaml-session.nu
use ./lib/claude-api.nu

# Direct API call with session history
export def main [
    session_id: string        # session to load history from
    prompt: string            # prompt to send
    --model: string           # model alias (opus, sonnet, haiku)
    --framework: string       # framework name for session lookup (default: from config)
] {
    let ctx = (agent-provider load --framework $framework)
    let fw_name = $framework | default $ctx.fw_name
    
    yaml-session load $session_id $fw_name
    | append { role: "user", content: $prompt }
    | claude-api --model $model
}
