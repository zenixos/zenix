#!/usr/bin/env nu
# description: Discover services from Tailscale peers

use lib/style.nu

const PORT = 8900

def cache-file [] { $env.ZENIX_ROOT | path join "data/service/cache/services.yaml" }

# Discover services from Tailscale peers
export def main [] {
    mkdir ($env.ZENIX_ROOT | path join "data/service/cache")

    if (which tailscale | is-empty) {
        print -e (style err "tailscale not installed")
        exit 1
    }

    print "Scanning Tailscale peers for services..."

    let ts = (^tailscale status --json | from json)
    let self_host = ($ts | get Self.HostName)

    let peer_hosts = try {
        $ts.Peer | values | where Online == true | get HostName
    } catch { [] }
    let all_hosts = ([$self_host] | append $peer_hosts)

    mut services = {}
    for host in $all_hosts {
        print -n $"  ($host)... "

        let start = (date now)
        let response = try {
            http get --max-time 3sec $"http://($host):($PORT)/services"
        } catch { null }
        let latency_ms = ((date now) - $start | into int) / 1_000_000

        if $response == null { print "no response"; continue }

        let skills = ($response | get -o skills | default [])
        if ($skills | is-empty) { print "no skills"; continue }

        print $"($skills | length) skill\(s)"

        for skill in $skills {
            let host_entry = {
                latency_ms: $latency_ms
                accounts: ($skill | get -o accounts | default null)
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

    let cache = { scanned_at: (date now | format date "%Y-%m-%dT%H:%M:%S%z"), services: $services }
    $cache | to yaml | save -f (cache-file)

    let count = ($services | columns | length)
    match ($count > 0) {
        true => (print (style ok $"Cache updated: ($count) service\(s)"))
        _ => (print (style warn "No services found"))
    }
}
