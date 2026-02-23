# Show available subcommands for a skill

use ./style.nu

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
            { name: $name, description: $desc }
        }
    )

    let desc = (get-desc $skill_dir $skill_name)
    print $"(style label $skill_name) ($desc)\n"
    print "Subcommands:"
    style command-list $cmds $skill_name
}

# Read description from SKILL.md frontmatter
def get-desc [skill_dir: string, skill_name: string] {
    let md = ($skill_dir | path join "SKILL.md")
    if ($md | path exists) {
        let content = (open $md --raw)
        let desc = ($content | lines
            | where {|l| $l | str starts-with "description:" }
            | first | default ""
            | str replace "description:" "" | str trim)
        if ($desc | is-not-empty) { return $desc }
    }
    $skill_name
}
