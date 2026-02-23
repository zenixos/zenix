# Run zenix-scoped hooks for a given event

use ./hook-collect.nu

# Run all matching hooks for a skill event
# event: SkillStart | SkillEnd
# skill: the skill name being invoked (e.g. "agent")
export def main [event: string, skill: string] {
    let hooks = (hook-collect --scope zenix --event $event
        | where {|h| $skill =~ $h.matcher })

    $hooks | each {|h|
        let script = ($h.hooks_dir | path join $h.script)
        if ($script | path exists) {
            try { nu $script $skill } catch {|e| print -e $"hook error: ($script) — ($e.msg)" }
        }
    }
    null
}
