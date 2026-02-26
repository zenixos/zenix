# Service authentication: ACL + command permission checks

const ACL_FILE = (path self | path dirname | path dirname | path join "config/acl.yaml")

# Get caller identity from Tailscale whois
export def get-identity [source_ip: string] {
    let result = try {
        ^tailscale whois $source_ip --json | from json
    } catch { null }

    match $result {
        null => {
            let is_local = ($source_ip | str starts-with "127.")
            { device: (if $is_local { "localhost" } else { "unknown" }), user: ($env | get -o USER | default "unknown"), tailscale: false }
        }
        _ => {
            {
                device: ($result | get -o Node.ComputedName | default "unknown")
                user: ($result | get -o UserProfile.LoginName | default "unknown")
                tailscale: true
            }
        }
    }
}

# Get this machine's Tailscale hostname
export def get-hostname [] {
    try {
        ^tailscale status --json | from json | get Self.HostName
    } catch {
        hostname | str trim
    }
}

# Check device+user ACL access for a skill. Returns {allowed: bool, reason: string}
export def check-access [identity: record, skill_name: string] {
    let config = if ($ACL_FILE | path exists) { open $ACL_FILE } else { null }
    let services = ($config | get -o services | default null)

    # No config or no services section → allow (dev mode)
    if $services == null { return { allowed: true, reason: "no_config" } }

    let skill_rules = ($services | get -o $skill_name | default null)
    if $skill_rules == null { return { allowed: true, reason: "no_config" } }

    let access_rules = ($skill_rules | get -o access | default [])
    if ($access_rules | is-empty) { return { allowed: true, reason: "no_access_rules" } }

    let matched = $access_rules | any {|rule|
        let device_match = ($rule | get -o device | default "*") in ["*" $identity.device]
        let user_match = ($rule | get -o user | default "*") in ["*" $identity.user]
        $device_match and $user_match
    }

    if $matched {
        { allowed: true, reason: "access_granted" }
    } else {
        { allowed: false, reason: "access_denied" }
    }
}

# Check command permission in skill's users.yaml. Returns {allowed: bool, reason: string}
export def check-command [user: string, skill_name: string, command: string] {
    let files = (glob $"($env.ZENIX_ROOT)/*/($skill_name)/config/users.yaml")
    if ($files | is-empty) { return { allowed: true, reason: "no_users_config" } }

    let users = (open ($files | first) | get -o users | default {})
    if ($users | is-empty) { return { allowed: true, reason: "no_users_defined" } }

    let user_config = ($users | get -o $user | default null)
    if $user_config == null { return { allowed: false, reason: "user_not_found" } }

    let allowed_commands = ($user_config | get -o commands | default [])
    if ($allowed_commands | is-empty) or ($command in $allowed_commands) {
        { allowed: true, reason: "command_allowed" }
    } else {
        { allowed: false, reason: "command_not_allowed" }
    }
}
