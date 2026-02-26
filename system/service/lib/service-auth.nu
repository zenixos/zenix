use service-config.nu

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

# ACL: does this device+user have access to this skill?
export def check-access [identity: record, skill_name: string] {
    if not ($service_config.ACL_FILE | path exists) { return true }

    open $service_config.ACL_FILE
    | get -o services | get -o $skill_name | get -o access
    | default [{ device: "*", user: "*" }]
    | any {|rule|
        let d = ($rule.device? | default "*") in ["*" $identity.device]
        let u = ($rule.user? | default "*") in ["*" $identity.user]
        $d and $u
    }
}

# Permission: can this user run this command on this skill?
export def check-command [user: string, skill_name: string, command: string] {
    let file = (glob $"($env.ZENIX_ROOT)/*/($skill_name)/config/users.yaml" | first)
    if $file == null { return true }
    
    open $file
    | get -o users | get -o $user | get -o commands
    | default ["*"]
    | any {|c| $c == "*" or $c == $command }
}
