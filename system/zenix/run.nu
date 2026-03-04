#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use ./lib/remote-invoke.nu
use hook/lib/hook-runner.nu

def find-script [skill: string, cmd: string] {
    let skill_dir = glob $"($env.ZENIX_ROOT)/*/($skill)"
        | where {|p| ($p | path join "mod.nu") | path exists }
        | first | default null
    if $skill_dir == null { return null }

    let script = if $cmd != "" { $skill_dir | path join $"($cmd).nu" } else { null }
    match ($script | default "" | path exists) {
        true => $script
        _ => ($skill_dir | path join "mod.nu")
    }
}

def run-local [script: string, skill: string, args: list] {
    let hook_env = (hook-runner "SkillStart" $skill)
    let root = $env.ZENIX_ROOT
    let lib_paths = [$root $"($root)/system" $"($root)/plugin"] | str join (char record_sep)

    # Run script, pipe output to nuon for structured data
    let cmd = if ($args | is-empty) {
        $"source ($script); main | to nuon"
    } else {
        $"source ($script); main ...($args | to nuon) | to nuon"
    }
    let result = with-env $hook_env {
        do { nu --no-config-file -I $lib_paths -c $cmd } | complete
    }

    hook-runner "SkillEnd" $skill

    # Print stderr messages as-is
    if ($result.stderr | is-not-empty) { print -e ($result.stderr | str trim) }

    if $result.exit_code != 0 { exit $result.exit_code }

    # Parse stdout as nuon and return structured data
    let output = $result.stdout | str trim
    if ($output | is-empty) { return }
    try { $output | from nuon } catch { $output }
}

# Route to skills (default command)
export def --wrapped main [...args] {
    let args = $args | where {|a| $a != "" }
    if ($args | is-empty) { list; return }

    let skill = $args | first
    let cmd = $args | get -o 1 | default ""
    let rest = $args | skip (if $cmd == "" { 1 } else { 2 })

    let script = find-script $skill $cmd
    if $script != null {
        return (run-local $script $skill $rest)
    }

    let result = remote-invoke $skill $cmd $rest
    if $result == null {
        print -e $"Skill '($skill)' not found locally and mesh unavailable"
        exit 1
    }
    print $result
}
