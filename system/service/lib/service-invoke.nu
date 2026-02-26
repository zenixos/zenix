use service-scan.nu
use service-config.nu

def resolve-skill [skill: string] {
    let data = (service-scan load-cache | get -o $skill)
    if $data != null { return $data }

    print -e $"[info] Skill '($skill)' not in cache, scanning..."
    let result = (service-scan refresh-cache)
    if $result.error? != null { return null }
    $result.services | get -o $skill
}

def get-current-user [] {
    try {
        ^tailscale status --json | from json | get Self.UserProfile.LoginName
    } catch {
        $env.USER?
    }
}

def resolve-hosts [skill_data: record, user: string] {
    let hosts = ($skill_data | get -o hosts | default {})
    let accessible = $hosts | columns | where {|host|
        let accounts = ($hosts | get $host | get -o accounts)
        $accounts == null or ($user in $accounts)
    }
    if ($accessible | is-empty) { return [] }

    let mode = ($skill_data | get -o mode | default "fastest")
    match $mode {
        "aggregate" => $accessible
        _ => {
            let best = $accessible
            | sort-by {|h| $hosts | get $h | get -o latency_ms | default 99999 }
            | first
            [$best]
        }
    }
}

def invoke-host [host: string, skill: string, command: string, args: list] {
    let request = { args: $args } | to json

    try {
        let response = (http post -t application/json
            $"http://($host):($service_config.PORT)/($skill)/($command)"
            $request)
        $response | merge { host: $host }
    } catch {
        { ok: false, error: "no_response", host: $host }
    }
}

def format-result [result: record, host: string] {
    match ($result | get -o ok | default false) {
        true => ($result | get -o stdout | default "")
        _ => {
            let err = ($result | get -o error | default ($result | get -o stderr | default ""))
            if $err != "" { print -e $"[warn] ($host): ($err)" }
        }
    }
}

export def main [skill: string, command: string, ...args: string] {
    let skill_data = (resolve-skill $skill)
    if $skill_data == null {
        print -e $"[error] No hosts available for ($skill)"
        return
    }

    let user = (get-current-user)
    let hosts = (resolve-hosts $skill_data $user)
    if ($hosts | is-empty) {
        print -e $"[error] No accessible hosts for ($skill)"
        return
    }

    for host in $hosts {
        print -e $"[($host)] Calling ($skill) ($command)..."
        let result = (invoke-host $host $skill $command $args)
        format-result $result $host
    }
}
