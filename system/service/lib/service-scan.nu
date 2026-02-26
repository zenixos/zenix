use service-config.nu

def probe-host [host: string] {
    let start = (date now)
    let response = try {
        http get --max-time 3sec $"http://($host):($service_config.PORT)/services"
    } catch { null }
    let latency_ms = ((date now) - $start | into int) / 1_000_000

    { response: $response, latency_ms: $latency_ms }
}

def scan-hosts [hosts: list] {
    $hosts | each {|host|
        let probe = (probe-host $host)
        if $probe.response == null { return [] }
        $probe.response | get -o skills | default []
        | each {|skill| {
            host: $host, skill: $skill.name
            mode: ($skill | get -o mode | default "fastest")
            latency_ms: $probe.latency_ms
            accounts: ($skill | get -o accounts)
            commands: ($skill | get -o commands | default {})
        }}
    } | flatten
}

def build-services [entries: list] {
    $entries | reduce -f {} {|e, acc|
        let host_entry = { latency_ms: $e.latency_ms, accounts: $e.accounts, commands: $e.commands }
        if ($acc | get -o $e.skill) != null {
            $acc | update $e.skill {
                $in | update hosts { $in | insert $e.host $host_entry }
            }
        } else {
            $acc | insert $e.skill { mode: $e.mode, hosts: { ($e.host): $host_entry } }
        }
    }
}

def get-peers [] {
    let ts = (^tailscale status --json | from json)
    let self_host = ($ts | get Self.HostName)
    let peer_hosts = try { $ts.Peer | values | where Online == true | get HostName } catch { [] }
    [$self_host] | append $peer_hosts
}

export def refresh-cache [] {
    if (which tailscale | is-empty) { return null }

    let hosts = (get-peers)
    let entries = (scan-hosts $hosts)
    let services = (build-services $entries)

    mkdir $service_config.CACHE_DIR
    { scanned_at: (date now | format date "%Y-%m-%dT%H:%M:%S%z"), services: $services }
    | to yaml | save -f $service_config.CACHE_FILE

    { count: ($services | columns | length), services: $services, hosts: $hosts }
}

export def load-cache [] {
    if not ($service_config.CACHE_FILE | path exists) { return null }
    open $service_config.CACHE_FILE | get -o services
}
