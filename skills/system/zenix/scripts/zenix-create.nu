#!/usr/bin/env nu
# description: Create new skill from template

export def main [name: string] {
    let skills_dir = ($env.ZENIX_ROOT | path join "skills")
    let data_root = ($env.ZENIX_ROOT | path join "data")
    let zenix_dir = ($skills_dir | path join "system" "zenix")
    let system_dir = ($skills_dir | path join "system")

    # Reserved names
    let reserved = ["list" "create" "sync" "convert" "doctor" "help"]
    if $name in $reserved {
        print -e $"Cannot create skill with reserved name: ($name)"
        exit 1
    }

    # Always create in local/
    let skill_dir = ($skills_dir | path join "local" $name)
    let data_dir = ($data_root | path join $name)

    if ($skill_dir | path exists) {
        print -e $"Skill already exists: ($skill_dir)"
        exit 1
    }

    # Copy core template
    let template = ($zenix_dir | path join "templates" "_starter")
    if not ($template | path exists) {
        print -e $"Template not found: ($template)"
        exit 1
    }

    cp -r $template $skill_dir
    print $"  created ($skill_dir)"

    # Merge templates from other system skills
    let merged = (
        glob $"($system_dir)/*/templates/_starter"
        | where {|t| not ($t | str contains "/zenix/") }
        | each {|starter|
            cp -r ($"($starter)/*" | into glob) $skill_dir
            $starter | path dirname | path dirname | path basename
        }
    )
    if ($merged | is-not-empty) {
        print $"  merged templates from: ($merged | str join ', ')"
    }

    # Rename template script
    let template_script = ($skill_dir | path join "scripts" "{{name}}.nu")
    if ($template_script | path exists) {
        mv $template_script ($skill_dir | path join "scripts" $"($name).nu")
    }

    # Replace placeholders in all files
    let name_upper = ($name | str upcase | str replace -a "-" "_")
    glob $"($skill_dir)/**/*"
    | where {|f| ($f | path type) == "file" }
    | each {|f|
        let content = (open $f --raw)
        if ($content | str contains "{{name}}") or ($content | str contains "{{NAME}}") {
            $content
            | str replace -a "{{name}}" $name
            | str replace -a "{{NAME}}" $name_upper
            | save -f $f
        }
    }
    print "  replaced placeholders"

    # Create data directory and symlink
    mkdir $data_dir
    # Remove placeholder data dir if template included one, then symlink
    rm -rf ($skill_dir | path join "data")
    ^ln -s $data_dir ($skill_dir | path join "data")
    print $"  data → ($data_dir)"

    # Remove .gitkeep files
    glob $"($skill_dir)/**/.gitkeep" | each {|f| rm $f }

    print ""
    print $"Skill created: ($skill_dir)"
    print ""
    print "Next steps:"
    print $"  1. Edit scripts/($name).nu"
    print "  2. Run `zenix sync` to register commands"
}
