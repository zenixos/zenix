# Two-layer auth: ACL (device+user) → command permission (per-skill users.yaml)

const ACL_FILE = (path self | path dirname | path dirname | path join "config/acl.yaml")

# Identify caller via Tailscale whois (source IP → device + user)
export def get-identity [source_ip: string] {
    let ts = try { ^tailscale whois $source_ip --json | from json } catch { null }

    match $ts {
        null => {
            let device = match ($source_ip | str starts-with "127.") { true => "localhost", _ => null }
            { device: $device, user: $env.USER?, tailscale: false }
        }
        _ => {
            {
                device: $ts.Node?.ComputedName?
                user: $ts.UserProfile?.LoginName?
                tailscale: true
            }
        }
    }
}

# This machine's Tailscale hostname
export def get-hostname [] {
    try { ^tailscale status --json | from json | get Self.HostName } catch { hostname | str trim }
}

# Layer 1: Check device+user ACL for a skill
export def check-access [identity: record, skill_name: string] {
    let services = if ($ACL_FILE | path exists) { (open $ACL_FILE).services? } else { null }

    if $services == null { return { allowed: true, reason: "no_config" } }

    let skill_acl = $services | get -o $skill_name | default null
    if $skill_acl == null { return { allowed: true, reason: "no_config" } }

    let access_rules = $skill_acl.access? | default []
    if ($access_rules | is-empty) { return { allowed: true, reason: "no_access_rules" } }

    let matched = $access_rules | any {|rule|
        let device_match = ($rule.device? | default "*") in ["*" $identity.device]
        let user_match = ($rule.user? | default "*") in ["*" $identity.user]
        $device_match and $user_match
    }

    match $matched {
        true => { allowed: true, reason: "access_granted" }
        _ => { allowed: false, reason: "access_denied" }
    }
}

# Layer 2: Check command permission in skill's users.yaml
export def check-command [user: string, skill_name: string, command: string] {
    let files = (glob $"($env.ZENIX_ROOT)/*/($skill_name)/config/users.yaml")
    if ($files | is-empty) { return { allowed: true, reason: "no_users_config" } }

    let users = (open ($files | first)).users? | default {}
    if ($users | is-empty) { return { allowed: true, reason: "no_users_defined" } }

    let user_config = $users | get -o $user | default null
    if $user_config == null { return { allowed: false, reason: "user_not_found" } }

    # empty commands list = allow all
    let allowed_commands = $user_config.commands? | default []

    match (($allowed_commands | is-empty) or ($command in $allowed_commands)) {
        true => { allowed: true, reason: "command_allowed" }
        _ => { allowed: false, reason: "command_not_allowed" }
    }
}
