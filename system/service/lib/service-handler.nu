use service-config.nu
use service-discover.nu
use service-auth.nu

let skills = (service-discover)
let hostname = (service-auth get-hostname)

def with-status [status: int] {
    $in | metadata set --merge {"http.response": {status: $status}}
}

def resolve-route [path: string, skills: list] {
    let parts = ($path | str trim -c '/' | split row '/')
    if ($parts | length) < 2 {
        return { error: "invalid_path", message: "Expected /{skill}/{command}", status: 400 }
    }

    let skill_name = ($parts | first)
    let command = ($parts | get 1)

    let skill = ($skills | where name == $skill_name | first)
    if $skill == null {
        return { error: "skill_not_found", skill: $skill_name, status: 404 }
    }

    { skill: $skill_name, command: $command }
}

def check-auth [req: record, skill_name: string, command: string] {
    let identity = (service-auth get-identity ($req.remote_ip? | default "127.0.0.1"))

    let acl = (service-auth check-access $identity $skill_name)
    if not $acl.allowed {
        return { allowed: false, response: { error: "access_denied", reason: $acl.reason, device: $identity.device, user: $identity.user } }
    }

    let perm = (service-auth check-command $identity.user $skill_name $command)
    if not $perm.allowed {
        return { allowed: false, response: { error: "command_not_allowed", reason: $perm.reason, user: $identity.user, command: $command } }
    }

    { allowed: true }
}

def execute [skill_name: string, command: string, body: string, hostname: string] {
    let args = if $body == "" { [] } else { ($body | from json).args? | default [] }

    let start = (date now)
    let result = (^zenix run --timeout 30sec $skill_name $command ...$args | complete)
    let duration_ms = ((date now) - $start | into int) / 1_000_000

    let response = match $result.exit_code {
        0 => { ok: true, stdout: $result.stdout, stderr: "" }
        _ => { ok: false, stdout: "", stderr: ($result.stderr | str trim) }
    }

    $response | merge { duration_ms: $duration_ms, host: $hostname }
}

def handle-post [req: record, body: string, skills: list, hostname: string] {
    let route = (resolve-route $req.path $skills)
    if $route.error? != null { return ($route | with-status $route.status) }

    let auth = (check-auth $req $route.skill $route.command)
    if not $auth.allowed { return ($auth.response | with-status 403) }

    execute $route.skill $route.command $body $hostname
}

{|req|
    let body = $in
    let path = ($req.path | str trim -c '/')

    match [$req.method $path] {
        ["GET" "health"] => { status: "ok", host: $hostname }
        ["GET" "services"] => { host: $hostname, port: $service_config.PORT, skills: $skills }
        ["POST" $_] => (handle-post $req ($body | default "") $skills $hostname)
        _ => ({ error: "not_found" } | with-status 404)
    }
}
