# Show available commands for a skill

export def show [skill_name: string, skill_dir: string] {
    let cmds = (
        glob $"($skill_dir)/*.nu"
        | where {|f| ($f | path basename) not-in ["mod.nu"] }
        | sort
        | each {|f|
            let name = ($f | path basename | str replace ".nu" "")
            let desc = (open $f --raw | lines
                | where {|l| $l | str starts-with "# description:" }
                | first | default ""
                | str replace "# description:" "" | str trim)
            { command: $"($skill_name) ($name)", description: $desc }
        }
    )
    print $"($skill_name) commands:\n"
    print ($cmds | table)
}
