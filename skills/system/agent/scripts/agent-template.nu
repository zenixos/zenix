#!/usr/bin/env nu
# description: Run agent from template or list templates

const SKILL_DIR = (path self | path dirname | path dirname)
const MD_PARSER = (path self | path dirname | path dirname | path dirname | path dirname | path join "zenix/lib/md.nu")

def parse-md [path: string] {
    nu $MD_PARSER $path | from nuon
}

def main [
    name?: string             # template name (omit to list all)
    prompt?: string           # prompt to send
    --mode(-m): string        # mode override (overrides template)
    --model: string           # model override (overrides template)
    --framework: string       # framework override (overrides template)
] {
    # No args: list available agent templates
    if $name == null {
        let agents = (glob $"($env.ZENIX_ROOT)/skills/*/*/agents/*.md")
        if ($agents | is-empty) {
            print "No agent templates found."
            return
        }
        $agents | each {|f|
            let parsed = (parse-md $f)
            let tpl_name = ($f | path basename | str replace ".md" "")
            let skill = ($f | path dirname | path dirname | path basename)
            let desc = ($parsed.meta | get -o description | default "(no description)")
            { name: $tpl_name, skill: $skill, description: $desc }
        } | table
        return
    }

    # Resolve template file
    let matches = (glob $"($env.ZENIX_ROOT)/skills/*/*/agents/($name).md")
    if ($matches | is-empty) {
        print -e $"Agent template not found: ($name)"
        exit 1
    }
    let template_file = ($matches | first)

    if $prompt == null {
        print -e $"Usage: agent template ($name) \"prompt\""
        exit 1
    }

    # Parse template
    let parsed = (parse-md $template_file)
    let meta = $parsed.meta

    # Resolve: CLI flags override template frontmatter
    let resolved_mode = if $mode != null { $mode } else { $meta | get -o mode }
    let resolved_model = if $model != null { $model } else { $meta | get -o model }
    let resolved_framework = if $framework != null { $framework } else { $meta | get -o framework }

    # Build system prompt: template body + resolved skills
    mut system_prompt = $parsed.content
    let skills_spec = ($meta | get -o skills | default "all")

    let skills_content = if $skills_spec == "none" {
        ""
    } else if $skills_spec == "all" {
        try { zenix list | to text } catch { "" }
    } else {
        let filters = if ($skills_spec | describe | str starts-with "list") {
            $skills_spec
        } else {
            $skills_spec | split row "," | str trim
        }
        try { zenix list ...$filters | to text } catch { "" }
    }

    if $skills_content != "" {
        $system_prompt = $"($system_prompt)\n\n# Skills\n\n($skills_content)"
    }

    # Build args for agent.nu
    mut args = []
    if $resolved_mode != null { $args = ($args | append ["--mode" $resolved_mode]) }
    if $resolved_model != null { $args = ($args | append ["--model" $resolved_model]) }
    if $resolved_framework != null { $args = ($args | append ["--framework" $resolved_framework]) }
    if $system_prompt != "" { $args = ($args | append ["--system-prompt" $system_prompt]) }
    $args = ($args | append [$prompt])

    exec nu ($SKILL_DIR | path join "scripts/agent.nu") ...$args
}
