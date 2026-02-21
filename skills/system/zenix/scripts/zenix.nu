#!/usr/bin/env nu
# description: Route to skills (default command)

export def --wrapped main [...args] {
    let args = ($args | where {|a| $a != ""})

    if ($args | is-empty) {
        nu ($env.ZENIX_ROOT | path join "skills/system/zenix/scripts/zenix-list.nu")
        return
    }

    let skill = ($args | first)
    let rest = ($args | skip 1)

    # Try zenix's own subcommands first: zenix list, zenix sync, zenix create
    let zenix_script = ($env.ZENIX_ROOT | path join $"skills/system/zenix/scripts/zenix-($skill).nu")
    if ($zenix_script | path exists) {
        nu $zenix_script ...$rest
        return
    }

    # Route to skill: zenix work on "task" → skills/*/work/scripts/work-on.nu
    let cmd = ($rest | get -o 0 | default "")
    let cmd_rest = ($rest | skip 1)

    # Try <skill>-<cmd>.nu first
    if $cmd != "" and (not ($cmd | str starts-with "-")) {
        let script = (glob $"($env.ZENIX_ROOT)/skills/*/($skill)/scripts/($skill)-($cmd).nu" | get -o 0)
        if $script != null {
            nu $script ...$cmd_rest
            return
        }
    }

    # Fallback to <skill>.nu (default command, passes all args including flags)
    let default_script = (glob $"($env.ZENIX_ROOT)/skills/*/($skill)/scripts/($skill).nu" | get -o 0)
    if $default_script != null {
        nu $default_script ...$rest
        return
    }

    print -e $"Unknown: zenix ($args | str join ' ')"
    print -e "Run `zenix` to see available skills."
    exit 1
}
