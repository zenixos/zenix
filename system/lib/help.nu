# Show available subcommands for a skill

use ./style.nu

export def show [skill_name: string, skill_dir: string] {
    let cmds = (
        glob $"($skill_dir)/*.nu"
        | where {|f| ($f | path basename) not-in ["mod.nu"] }
        | sort
        | each {|f|
            let name = ($f | path basename | str replace ".nu" "")
            let content = (open $f --raw)
            let desc = ($content | lines
                | where {|l| $l | str starts-with "# description:" }
                | first | default ""
                | str replace "# description:" "" | str trim)
            let has_interactive = ($content | str contains "--interactive (-i)")
            { category: "commands", name: $"($skill_name) ($name)", description: $desc, cmd: $name, interactive: $has_interactive }
        }
    )

    let desc = (get-desc $skill_dir $skill_name)
    print (style header $skill_name)
    print $desc
    style catalog ($cmds | select category name description)
    
    show-aliases $skill_name ($cmds | where interactive)
}

# Show aliases section: existing ones first, then suggestions
def show-aliases [skill_name: string, interactive_cmds: list] {
    if ($interactive_cmds | is-empty) { return }
    
    # Get existing aliases from scope
    let existing = (scope aliases | get name)
    
    # Build alias suggestions
    let aliases = $interactive_cmds | each {|c|
        let s = ($skill_name | split chars | first)
        let c_char = ($c.cmd | split chars | first)
        let short = $"($s)($c_char)"
        let cmd = $"($skill_name) ($c.cmd) -i"
        let is_set = ($short in $existing)
        { short: $short, cmd: $cmd, is_set: $is_set }
    }
    
    let set_aliases = ($aliases | where is_set)
    let suggested = ($aliases | where { not $in.is_set })
    
    print $"\n(style header 'aliases')"
    
    # Show existing aliases (normal style)
    for a in $set_aliases {
        print $"  ($a.short) = ($a.cmd)"
    }
    
    # Show suggestions (dim, with hint)
    if ($suggested | is-not-empty) {
        for a in $suggested {
            print $"  (style dim $'($a.short) = ($a.cmd)')  (style dim '← add to env.nu')"
        }
    }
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
