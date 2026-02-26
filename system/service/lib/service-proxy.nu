# Client-side transparent remote skill routing
# Checks if skill is remote, routes to best host(s) by mode

const PORT = 8900

def cache-file [] { $env.ZENIX_ROOT | path join "data/service/cache/services.yaml" }

# Check if a skill is remote (not local, but in cache)
export def is-remote [skill: string] {
    let local = (glob $"($env.ZENIX_ROOT)/*/($skill)/mod.nu")
    if ($local | is-not-empty) { return false }

    if not ((cache-file) | path exists) { return false }
    (open (cache-file) | get -o services | default {} | get -o $skill) != null
}

# Get current user's Tailscale identity
def get-current-user [] {
    try {
        ^tailscale status --json | from json | get Self.UserProfile.LoginName
    } catch {
        $env | get -o USER | default "unknown"
    }
}

# Load skill from cache
def load-skill [skill: string] {
    if not ((cache-file) | path exists) { return null }
    open (cache-file) | get -o services | default {} | get -o $skill | default null
}

# Filter hosts by user account access
def filter-hosts [hosts: record, user: string] {
    $hosts | columns | where {|host|
        let accounts = ($hosts | get $host | get -o accounts | default null)
        $accounts == null or ($user in $accounts)
    }
}

# Get best host(s) for a skill based on mode
def get-hosts [skill_data: record, user: string] {
    let hosts = ($skill_data | get -o hosts | default {})
    let accessible = (filter-hosts $hosts $user)
    if ($accessible | is-empty) { return [] }

    let mode = ($skill_data | get -o mode | default "fastest")
    match $mode {
        "aggregate" => $accessible
        _ => {
            # Return lowest-latency host
            let best = $accessible | sort-by {|h| $hosts | get $h | get -o latency_ms | default 99999 } | first
            [$best]
        }
    }
}

# Invoke skill on a single remote host
def invoke-host [host: string, skill: string, command: string, args: list] {
    let request = { args: $args } | to json
    let timeout_sec = 10

    try {
        let response = (http post -t application/json
            $"http://($host):($PORT)/($skill)/($command)"
            $request)
        $response | merge { host: $host }
    } catch {
        { ok: false, error: "no_response", host: $host }
    }
}

# Main entry: route skill command to remote host(s)
export def invoke [skill: string, command: string, ...args: string] {
    let skill_data = (load-skill $skill)

    # Auto-scan if not in cache
    if $skill_data == null {
        print -e $"[info] Skill '($skill)' not in cache, scanning..."
        nu ($env.ZENIX_ROOT | path join "system/service/scan.nu")
        let retry = (load-skill $skill)
        if $retry == null {
            print -e $"[error] No hosts available for ($skill)"
            return
        }
    }

    let user = (get-current-user)
    let mode = ($skill_data | get -o mode | default "fastest")
    let hosts = (get-hosts $skill_data $user)

    if ($hosts | is-empty) {
        print -e $"[error] No accessible hosts for ($skill)"
        print -e "[info] Run: zenix run service scan"
        return
    }

    match $mode {
        "aggregate" => {
            for host in $hosts {
                print -e $"[($host)] Calling ($skill) ($command)..."
                let result = (invoke-host $host $skill $command $args)
                if ($result | get -o ok | default false) {
                    let stdout = ($result | get -o stdout | default "")
                    if $stdout != "" { print $stdout }
                } else {
                    let err = ($result | get -o error | default ($result | get -o stderr | default "unknown"))
                    print -e $"[warn] ($host): ($err)"
                }
            }
        }
        _ => {
            let host = ($hosts | first)
            print -e $"[($host)] Calling ($skill) ($command)..."
            let result = (invoke-host $host $skill $command $args)
            let stdout = ($result | get -o stdout | default "")
            if $stdout != "" { print $stdout }
            if not ($result | get -o ok | default false) {
                let stderr = ($result | get -o stderr | default "")
                if $stderr != "" { print -e $stderr }
            }
        }
    }
}

# Refresh cache if skill not found
export def refresh-if-needed [skill: string] {
    if not ((cache-file) | path exists) or (load-skill $skill) == null {
        print -e $"[info] Skill '($skill)' not in cache, scanning..."
        nu ($env.ZENIX_ROOT | path join "system/service/scan.nu")
    }
}
