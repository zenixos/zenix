# Collect hook configs from script frontmatter

use ~/zenix/lib/frontmatter.nu

# Collect all hooks from script frontmatter
# Returns: [{ event, scope, script, matcher, timeout, description, hooks_dir, skill_dir }]
# All fields guaranteed present. matcher/description default to "", timeout to null.
export def main [
    --event(-e): string   # filter by event name (regex)
    --scope(-s): string   # filter by scope (exact match)
    --skill: string       # filter by skill name (regex)
] {
    glob $"($env.ZENIX_ROOT)/*/*/hooks/*.{sh,nu}"
    | each {|file|
        let meta = (frontmatter parse $file)
        if $meta == null or ($meta | get -o hook | default "") == "" { return null }

        let hooks_dir = ($file | path dirname)
        let skill_dir = ($hooks_dir | path dirname)
        let timeout_raw = ($meta | get -o timeout | default "")
        let timeout = if ($timeout_raw | is-not-empty) { $timeout_raw | into int } else { null }

        {
            event: $meta.hook
            scope: ($meta | get -o scope | default "")
            script: ($file | path basename)
            matcher: ($meta | get -o matcher | default "")
            timeout: $timeout
            description: ($meta | get -o description | default "")
            hooks_dir: $hooks_dir
            skill_dir: $skill_dir
        }
    }
    | where {|x| $x != null }
    | if $event != null { where {|h| $h.event =~ $event } } else { $in }
    | if $scope != null { where {|h| $h.scope == $scope } } else { $in }
    | if $skill != null { where {|h| ($h.skill_dir | path basename) =~ $skill } } else { $in }
}
