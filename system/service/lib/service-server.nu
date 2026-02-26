use service-config.nu
use service-discover.nu
use service-auth.nu

let skills = (service-discover)
let hostname = (service-auth get-hostname)

def with-status [status: int] {
    $in | metadata set --merge {"http.response": {status: $status}}
}

def parse-route [path: string, skills: list] {
    let parts = ($path | str trim -c '/' | split row '/')
    let skill = ($parts | get -o 0)
    let command = ($parts | get -o 1)
    if ($skills | where name == $skill | is-empty) { return null }
    { skill: $skill, command: $command }
}

def check-auth [req: record, skill_name: string, command: string] {
    let identity = (service-auth get-identity ($req.remote_ip? | default "127.0.0.1"))
    (service-auth check-access $identity $skill_name) and (service-auth check-command $identity.user $skill_name $command)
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
    let route = (parse-route $req.path $skills)
    if $route == null { return ({ error: "not_found" } | with-status 404) }

    if not (check-auth $req $route.skill $route.command) { return ({ error: "forbidden" } | with-status 403) }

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
