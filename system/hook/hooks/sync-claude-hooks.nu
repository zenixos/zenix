#!/usr/bin/env nu
# hook: SkillStart
# scope: zenix
# matcher: agent
# description: Sync hook configs to .claude/settings.json before agent launch

let settings = ($env.ZENIX_ROOT | path join ".claude/settings.json")
if not ($settings | path exists) { exit }

let settings_mtime = ($settings | path expand | ls $in | get 0.modified)

let stale = (glob $"($env.ZENIX_ROOT)/*/*/hooks/*.{sh,nu}"
    | any {|f| ($f | path expand | ls $in | get 0.modified) > $settings_mtime })

if $stale {
    nu ($env.ZENIX_ROOT | path join "system/hook/build.nu")
}
