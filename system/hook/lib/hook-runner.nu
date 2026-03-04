# Run zenix-scoped hooks for a given event

use ./hook-collect.nu

# Parse hook stdout as NUON record
def parse-hook-output [output: string] {
    let trimmed = ($output | str trim)
    if ($trimmed | is-empty) { return {} }
    try { $trimmed | from nuon } catch { {} }
}

# Run all matching hooks for a skill event
# event: SkillStart | SkillEnd
# skill: the skill name being invoked (e.g. "agent")
# Returns: record of env vars to set (from hook stdout as NUON)
export def main [event: string, skill: string]: nothing -> record {
    let hooks = (hook-collect --scope zenix --event $event
        | where {|h| $skill =~ $h.matcher })

    mut env_vars = {}
    for h in $hooks {
        let script = ($h.hooks_dir | path join $h.script)
        if ($script | path exists) {
            let result = try { ^nu $script $skill | complete } catch {|e|
                print -e $"hook error: ($script) — ($e.msg)"
                null
            }
            if $result != null and $result.exit_code == 0 {
                $env_vars = ($env_vars | merge (parse-hook-output $result.stdout))
            }
        }
    }
    $env_vars
}
