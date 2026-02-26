#!/usr/bin/env nu
# description: Test connectivity to a service host

use lib/style.nu
use lib/service-config.nu

# Test connectivity to a service host
export def main [host: string] {
    print $"Pinging ($host):($service_config.PORT)..."

    let start = (date now)
    let response = try {
        http get --max-time 5sec $"http://($host):($service_config.PORT)/health"
    } catch { null }
    let latency_ms = ((date now) - $start | into int) / 1_000_000

    if $response == null {
        print -e (style err $"No response from ($host):($service_config.PORT)")
        exit 1
    }

    let status = ($response | get -o status | default "unknown")
    let remote_host = ($response | get -o host | default "unknown")

    if $status == "ok" {
        print (style ok $"Connected to ($remote_host) \(($latency_ms)ms)")
    } else {
        print (style warn $"Unexpected response: ($response | to json)")
    }

    # Fetch services
    print ""
    print "Services:"
    let services = try {
        http get --max-time 5sec $"http://($host):($service_config.PORT)/services"
    } catch { null }

    if $services != null {
        let skills = ($services | get -o skills | default [])
        for s in $skills {
            print $"  ($s.name) \(($s | get -o mode | default 'fastest'))"
        }
    } else {
        print "  (unable to fetch)"
    }
}
