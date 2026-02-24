#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use ~/zenix/system/hook/lib/skill-hooks.nu

# Search dirs for skill resolution
const SEARCH_DIRS = ["system" "core" "skills"]

# Resolve skill dir from search paths
def find-skill-dir [skill: string] {
    $SEARCH_DIRS
    | each {|d| $env.ZENIX_ROOT | path join $d $skill }
    | where {|p| $p | path exists }
    | first | default ""
}

# Route to skills (default command)
export def --wrapped main [...args] {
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
            skill-hooks "SkillStart" $skill
            nu $script ...$cmd_rest
            skill-hooks "SkillEnd" $skill
            return
        }
    }

    # No subcommand or unknown subcommand: run mod.nu (shows help)
    let mod_script = ($skill_dir | path join "mod.nu")
    if ($mod_script | path exists) {
        nu $mod_script ...$rest
        return
    }

    print -e $"Unknown: zenix run ($args | str join ' ')"
    print -e "Run `zenix list` to see available skills."
    exit 1
}
