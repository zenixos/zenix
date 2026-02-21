#!/usr/bin/env nu
# description: Start or resume agent session

const SKILL_DIR = (path self | path dirname | path dirname)
const CONFIG_FILE = (path self | path dirname | path dirname | path join "config/provider.yaml")

def load-config [] {
    let config = (open $CONFIG_FILE)
    let fw_name = ($config.frameworks.default)
    let fw = ($config.frameworks | get $fw_name)
    {
        config: $config
        framework_name: $fw_name
        framework: $fw
    }
}

def main [
    prompt?: string           # prompt to send (omit for interactive)
    --mode(-m): string        # mode preset (bypass, auto, once, readonly)
    --model: string           # model alias (opus, sonnet, haiku)
    --framework: string       # framework name (default: from config)
    --system-prompt: string   # prepend to system prompt
    --resume: string          # session UUID (internal, from agent-resume)
    --project: string         # project dir (internal, from agent-resume)
] {
    # No args at all: open claude interactively
    if $prompt == null and $resume == null {
        exec claude
    }

    # Load config
    let ctx = (load-config)
    let config = $ctx.config
    let fw_name = if $framework != null { $framework } else { $ctx.framework_name }
    let fw = if $framework != null { $config.frameworks | get $fw_name } else { $ctx.framework }
    let command = $fw.command

    # Session ID: from --resume or generate new
    let session_id = if $resume != null {
        $resume
    } else {
        uuidgen | str trim | str downcase
    }

    # Derived identifiers
    let prefix = $fw.prefix
    let display_id = $"($prefix)-($session_id | str substring 0..8)"
    let workspace = ($env.HOME | path join $".workspace/($display_id)")
    let project = if $project != null {
        $project
    } else {
        try { git rev-parse --show-toplevel | str trim } catch { pwd }
    }

    # Resolve mode
    let mode = if $mode != null { $mode } else { $fw.defaults.mode }
    let mode_flags = ($fw.modes | get $mode | split row " ")

    # Build CLI args
    mut args = $mode_flags

    if $resume != null {
        # Resume: just pass --resume
        $args = ($args | append ["--resume" $session_id])
    } else {
        # New session: workspace + session-id + index
        mkdir $workspace
        $args = ($args | append ["--session-id" $session_id])
        $args = ($args | append ["--add-dir" ($env.HOME | path join ".workspace")])

        # Record to session index
        session-index-add $display_id $session_id $fw_name $project

        # Build session context as system prompt prefix
        let ws_context = ([
            "# Session Info"
            $"display_id: ($display_id)"
            $"session_id: ($session_id)"
            $"workspace: ($workspace)"
            $"project: ($project)"
        ] | str join "\n")

        let combined_prompt = if $system_prompt != null {
            $"($ws_context)\n\n($system_prompt)"
        } else {
            $ws_context
        }
        $args = ($args | append ["--append-system-prompt" $combined_prompt])
    }

    # Model override
    if $model != null {
        let model_id = ($config.models | get $model | get id)
        $args = ($args | append ["--model" $model_id])
    }

    # System prompt (resume case — no ws_context prefix)
    if $resume != null and $system_prompt != null {
        $args = ($args | append ["--append-system-prompt" $system_prompt])
    }

    # Prompt
    if $prompt != null {
        $args = ($args | append [$prompt])
    }

    # Execute
    let persist = (($fw | get -o persist | default false) and $mode != "once" and $resume == null and (which zmx | is-not-empty))

    if $persist {
        exec zmx attach $display_id $command ...$args
    } else {
        exec $command ...$args
    }
}

# Append a row to the session index TSV (with header row)
def session-index-add [display_id: string, session_id: string, framework: string, project: string] {
    let index_file = ($SKILL_DIR | path join "data/sessions.tsv")
    mkdir ($index_file | path dirname)
    if not ($index_file | path exists) {
        "display_id\tsession_id\tframework\tproject\n" | save $index_file
    }
    let row = ([$display_id $session_id $framework $project] | str join "\t")
    $"($row)\n" | save --append $index_file
}
