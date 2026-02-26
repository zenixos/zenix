# http-nu handler script for zenix-service
#
# Usage: http-nu :8900 -I <service/lib> -I <system> service-handler.nu
# Body arrives via $in (captured at top of closure)

use service-discover.nu
use service-auth.nu

# Pre-compute at startup
let skills = (service-discover)
let hostname = (service-auth get-hostname)

def handle-post [req: record, body: string, skills: list, hostname: string] {
    let parts = ($req.path | str trim -c '/' | split row '/')
    if ($parts | length) < 2 {
        return { error: "invalid_path", message: "Expected /{skill}/{command}" }
    }

    let skill_name = ($parts | first)
    let command = ($parts | get 1)

    let skill = ($skills | where name == $skill_name | first | default null)
    if $skill == null {
        return { error: "skill_not_found", skill: $skill_name }
    }

    # Authenticate via Tailscale identity
    let identity = (service-auth get-identity ($req | get -o remote_ip | default "127.0.0.1"))

    let acl = (service-auth check-access $identity $skill_name)
    if not $acl.allowed {
        return { error: "access_denied", reason: $acl.reason, device: $identity.device, user: $identity.user }
    }

    let perm = (service-auth check-command $identity.user $skill_name $command)
    if not $perm.allowed {
        return { error: "command_not_allowed", reason: $perm.reason, user: $identity.user, command: $command }
    }

    # Parse args
    let parsed = (if $body == "" { {} } else { $body | from json })
    let args = ($parsed | get -o args | default [])

    # Get timeout
    let cmd_config = ($skill.commands | get -o $command | default {})
    let timeout_ms = ($cmd_config | get -o timeout_ms | default $skill.timeout_ms)

    # Execute skill
    let start = (date now)
    let result = try {
        let output = (^zenix run $skill_name $command ...$args)
        { ok: true, exit_code: 0, stdout: $output, stderr: "" }
    } catch {|e|
        { ok: false, exit_code: 1, stdout: "", stderr: ($e.msg | default "unknown error") }
    }
    let duration_ms = ((date now) - $start | into int) / 1_000_000

    $result | merge { duration_ms: $duration_ms, host: $hostname }
}

# Handler closure — returned to http-nu
{|req|
    let body = $in
    let path = ($req.path | str trim -c '/')

    match [$req.method $path] {
        ["GET" "health"] => { status: "ok", host: $hostname }
        ["GET" "services"] => { host: $hostname, port: 8900, skills: $skills }
        ["POST" $_] => (handle-post $req ($body | default "") $skills $hostname)
        _ => { error: "not_found" }
    }
}
