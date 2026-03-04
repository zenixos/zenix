#!/usr/bin/env nu
# description: Route to skills (default command)

use ./list.nu
use lib/timeout.nu
use hook/lib/hook-runner.nu

def parse-args [args: list] {
    let args = ($args | where {|a| $a != ""})
    if ($args | is-empty) { return null }
    let rest = ($args | skip 1)
    { skill: ($args | first), cmd: ($rest | get -o 0 | default ""), rest: $rest, cmd_rest: ($rest | skip 1) }
}

def get-skill-dir [skill: string] {
    glob $"($env.ZENIX_ROOT)/*/($skill)"
    | where {|p| ($p | path join "mod.nu") | path exists }
    | first | default ""
}

def resolve-route [skill_dir: string, cmd: string, rest: list, cmd_rest: list] {
    let script = if ($cmd != "") { $skill_dir | path join $"($cmd).nu" } else { "" }

    match [($script | path exists) ($skill_dir != "")] {
        [true _] => { type: "local", script: $script, args: $cmd_rest }
        [_ true] => { type: "local", script: ($skill_dir | path join "mod.nu"), args: $rest }
        _ => { type: "remote" }
    }
}

def run-script [script: string, skill: string, args: list, timeout_dur: any] {
    let hook_env = (hook-runner "SkillStart" $skill)

    let root = $env.ZENIX_ROOT
    let lib_paths = [$root $"($root)/system" $"($root)/plugin"] | str join (char record_sep)

    let result = if $timeout_dur == null {
        try {
            with-env $hook_env { nu -I $lib_paths $script ...$args }
            { ok: true }
        } catch {|e|
            { ok: false, value: ($e.msg | default "") }
        }
    } else {
        let r = (with-env $hook_env { timeout $timeout_dur { nu -I $lib_paths $script ...$args } })
        if $r.ok { print -r ($r.value | default "") }
        $r
    }

    hook-runner "SkillEnd" $skill

    if not $result.ok {
        if ($result.timed_out? | default false) { print -e $"Timed out after ($timeout_dur)" }
        else { print -e ($result.value | default "") }
        exit 1
    }
}

# Route to skills (default command)
export def --wrapped main [--timeout: duration, ...args] {
    let p = (parse-args $args)
    if $p == null { list; return }

    let route = (resolve-route (get-skill-dir $p.skill) $p.cmd $p.rest $p.cmd_rest)

    match $route.type {
        "local" => (run-script $route.script $p.skill $route.args $timeout)
        _ => {
            # Remote execution via mesh daemon
            let alive = (try { http get "http://localhost:5001/health" | from json } catch { null })
            if $alive == null {
                print -e $"Skill '($p.skill)' not found locally and mesh daemon not running"
                print -e "Start mesh: zenix mesh start"
                exit 1
            }

            let result = (try {
                http post --content-type application/json "http://localhost:5001/execute"
                    {skill: $p.skill, command: $p.cmd, args: $p.cmd_rest}
            } catch {|e|
                print -e $"Mesh execution failed: ($e.msg)"
                exit 1
            })

            if ($result | get -o stdout) != null { print ($result | get stdout) }
            else if ($result | get -o stderr) != null {
                print -e ($result | get stderr)
                exit ($result | get -o exit_code | default 1)
            }
        }
    }
}
