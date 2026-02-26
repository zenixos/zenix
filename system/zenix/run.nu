#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use ./lib/timeout.nu
use ~/zenix/system/hook/lib/skill-hooks.nu

# Resolve skill dir from search paths
def find-skill-dir [skill: string] {
    glob $"($env.ZENIX_ROOT)/*/($skill)"
    | where {|p| ($p | path join "mod.nu") | path exists }
    | first | default ""
}

def run-script [script: string, skill: string, args: list, timeout_dur: any] {
    skill-hooks "SkillStart" $skill

    if $timeout_dur == null {
        nu $script ...$args
    } else {
        let result = (timeout run $timeout_dur { nu $script ...$args })
        if $result.timed_out {
            print -e $"Timed out after ($timeout_dur)"
            skill-hooks "SkillEnd" $skill
            exit 1
        }
        if not $result.ok {
            print -e $result.value
            skill-hooks "SkillEnd" $skill
            exit 1
        }
        print -r $result.value
    }

    skill-hooks "SkillEnd" $skill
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
