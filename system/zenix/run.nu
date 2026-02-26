#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use lib/timeout.nu
use hook/lib/hook-runner.nu
use service/lib/service-invoke.nu

# Resolve skill dir from search paths
def find-skill-dir [skill: string] {
    glob $"($env.ZENIX_ROOT)/*/($skill)"
    | where {|p| ($p | path join "mod.nu") | path exists }
    | first | default ""
}

def run-script [script: string, skill: string, args: list, timeout_dur: any] {
    hook-runner "SkillStart" $skill

    let root = $env.ZENIX_ROOT
    let lib_paths = [$root $"($root)/system" $"($root)/plugin"] | str join (char record_sep)

    let result = if $timeout_dur == null {
        try {
            nu -I $lib_paths $script ...$args
            { ok: true }
        } catch {|e|
            { ok: false, value: ($e.msg | default "") }
        }
    } else {
        let r = (timeout $timeout_dur { nu -I $lib_paths $script ...$args })
        if $r.ok { print -r ($r.value | default "") }
        $r
    }

    if not $result.ok {
        match ($result.timed_out? | default false) {
            true => { print -e $"Timed out after ($timeout_dur)" }
            _ => { print -e ($result.value | default "") }
        }
    }

    hook-runner "SkillEnd" $skill

    if not $result.ok { exit 1 }
}

# Route to skills (default command)
export def --wrapped main [--timeout: duration, ...args] {
    let args = ($args | where {|a| $a != ""})
    if ($args | is-empty) { list; return }

    let skill = ($args | first)
    let rest = ($args | skip 1)
    let cmd = ($rest | get -o 0 | default "")
    let cmd_rest = ($rest | skip 1)

    let skill_dir = (find-skill-dir $skill)
    if $skill_dir == "" {
        print -e $"Unknown skill: ($skill)"
        print -e "Run `zenix list` to see available skills."
        exit 1
    }

    # Subcommand: zenix run agent list → agent/list.nu
    if $cmd != "" and (not ($cmd | str starts-with "-")) {
        let script = ($skill_dir | path join $"($cmd).nu")
        if ($script | path exists) {
            run-script $script $skill $cmd_rest $timeout
            return
        }
    }

    # No subcommand or unknown subcommand: run mod.nu (shows help)
    let mod_script = ($skill_dir | path join "mod.nu")
    if ($mod_script | path exists) {
        run-script $mod_script $skill $rest $timeout
        return
    }

    print -e $"Unknown: zenix run ($args | str join ' ')"
    print -e "Run `zenix list` to see available skills."
    exit 1
}
