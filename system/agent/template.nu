#!/usr/bin/env nu
# description: Run agent from template or list templates

use lib/md.nu
use lib/frontmatter.nu
use ./start.nu

# List all available agent templates
def list-templates [] {
    glob $"($env.ZENIX_ROOT)/*/*/agents/*.md"
    | each {|f|
        let parsed = (md parse $f)
        let tpl_name = ($f | path basename | str replace ".md" "")
        let skill = ($f | path dirname | path dirname | path basename)
        let desc = ($parsed.meta | get -o description | default "(no description)")
        { name: $tpl_name, skill: $skill, description: $desc }
    }
}

# Resolve skills content from template meta
def resolve-skills [meta: record] {
    let spec = ($meta | get -o skills | default "all")
    match $spec {
        "none" => ""
        "all" => (try { zenix list | to text } catch { "" })
        _ => {
            let filters = (frontmatter get-list $meta "skills")
            let all = (try { zenix list } catch { [] })
            $all | where name in $filters | to text
        }
    }
}

# Run agent from template or list templates
export def main [
    name?: string             # template name (omit to list all)
    prompt?: string           # prompt to send
    --mode(-m): string        # mode override (overrides template)
    --model: string           # model override (overrides template)
    --framework: string       # framework override (overrides template)
] {
    if $name == null {
        let templates = (list-templates)
        if ($templates | is-empty) { print "No agent templates found."; return }
        print ($templates | table)
        return
    }

    let matches = (glob $"($env.ZENIX_ROOT)/*/*/agents/($name).md")
    if ($matches | is-empty) {
        print -e $"Agent template not found: ($name)"
        exit 1
    }

    if $prompt == null {
        print -e $"Usage: agent template ($name) \"prompt\""
        exit 1
    }

    let parsed = (md parse ($matches | first))
    let meta = $parsed.meta

    let resolved_mode = $mode | default ($meta | get -o mode)
    let resolved_model = $model | default ($meta | get -o model)
    let resolved_framework = $framework | default ($meta | get -o framework)

    let skills_content = (resolve-skills $meta)
    let system_prompt = match $skills_content {
        "" => $parsed.content
        _ => $"($parsed.content)\n\n# Skills\n\n($skills_content)"
    }

    start $prompt --mode $resolved_mode --model $resolved_model --framework $resolved_framework --system-prompt $system_prompt
}
