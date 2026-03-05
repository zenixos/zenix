#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use ./lib/remote-invoke.nu
use ./lib/skill-discover.nu
use lib/frontmatter.nu
use hook/lib/hook-runner.nu

# Parse subprocess result: print stderr, exit on error, return structured data
def handle-result [result: record] {
    if ($result.stderr | is-not-empty) { print -e ($result.stderr | str trim) }
    if $result.exit_code != 0 { exit $result.exit_code }
    
    let output = $result.stdout | str trim
    if ($output | is-empty) { return }
    try { $output | from nuon } catch { $output }
}

def run-local [script: string, skill: string, args: list] {
    let hook_env = (hook-runner "SkillStart" $skill)
    let root = $env.ZENIX_ROOT
    let lib_paths = [$root $"($root)/system" $"($root)/plugin"] | str join (char record_sep)

    # Check frontmatter for output type
    let meta = (frontmatter parse $script)
    let is_data = ($meta.output? == "nuon")

    # Build arg string: quote non-flag args to preserve spaces, flags pass through
    let arg_str = ($args | each {|a| 
        if ($a | str starts-with "-") { $a } else { $"'($a)'" }
    } | str join " ")

    # Build command string to execute in subprocess
    let cmd = match ($args | is-empty) {
        true => $"source ($script); main"
        _ => $"source ($script); main ($arg_str)"
    }

    if $is_data {
        # Data command: capture output, parse as NUON
        let result = with-env $hook_env {
            do { nu --no-config-file -I $lib_paths -c $"($cmd) | to nuon" } | complete
        }
        hook-runner "SkillEnd" $skill
        handle-result $result
    } else {
        # Interactive (default): run directly without capture
        with-env $hook_env {
            nu -I $lib_paths -c $cmd
        }
        hook-runner "SkillEnd" $skill
    }
}

def parse-args [args: list] {
    let args = $args | where {|a| $a != "" }
    if ($args | is-empty) { return null }
    let skill = $args | first
    let cmd = $args | get -o 1 | default ""
    let rest = $args | skip (if $cmd == "" { 1 } else { 2 })
    { skill: $skill, cmd: $cmd, args: $rest }
}

# Route to skills (default command)
export def --wrapped main [...args] {
    let p = parse-args $args
    if $p == null { return (list) }

    let script = skill-discover script $p.skill $p.cmd
    if $script != null {
        return (run-local $script $p.skill $p.args)
    }

    let result = remote-invoke $p.skill $p.cmd $p.args
    if $result == null {
        print -e $"Skill '($p.skill)' not found locally and mesh unavailable"
        exit 1
    }
    print $result
}
