use service-config.nu

def probe-host [host: string] {
    let start = (date now)
    let response = try {
        http get --max-time 3sec $"http://($host):($service_config.PORT)/services"
    } catch { null }
    let latency_ms = ((date now) - $start | into int) / 1_000_000

    { response: $response, latency_ms: $latency_ms }
}

def collect-skills [hosts: list] {
    mut services = {}
    for host in $hosts {
        print -n $"  ($host)... "

        let probe = (probe-host $host)
        if $probe.response == null { print "no response"; continue }

        let skills = ($probe.response | get -o skills | default [])
        if ($skills | is-empty) { print "no skills"; continue }

        print $"($skills | length) skill\(s)"

        for skill in $skills {
            let host_entry = {
                latency_ms: $probe.latency_ms
                accounts: ($skill | get -o accounts)
                commands: ($skill | get -o commands | default {})
            }

            $services = if ($services | get -o $skill.name) != null {
                $services | update $skill.name {|s|
                    $s | get $skill.name | update hosts {|h| $h | get hosts | insert $host $host_entry }
                }
            } else {
                $services | insert $skill.name {
                    mode: ($skill | get -o mode | default "fastest")
                    hosts: { $host: $host_entry }
                }
            }
        }
    }
    $services
}

export def refresh-cache [] {
    if (which tailscale | is-empty) { return { error: "tailscale not installed" } }

    let ts = (^tailscale status --json | from json)
    let self_host = ($ts | get Self.HostName)
    let peer_hosts = try { $ts.Peer | values | where Online == true | get HostName } catch { [] }
    let all_hosts = ([$self_host] | append $peer_hosts)

    print "Scanning Tailscale peers for services..."
    let services = (collect-skills $all_hosts)

    mkdir $service_config.CACHE_DIR
    let cache = { scanned_at: (date now | format date "%Y-%m-%dT%H:%M:%S%z"), services: $services }
    $cache | to yaml | save -f $service_config.CACHE_FILE

    { count: ($services | columns | length), services: $services }
}

export def load-cache [] {
    if not ($service_config.CACHE_FILE | path exists) { return null }
    open $service_config.CACHE_FILE | get -o services | default {}
}

