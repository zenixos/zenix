#!/usr/bin/env nu
# description: List cached services

use lib/style.nu
use lib/service-config.nu

export def main [--json] {
    if not ($service_config.CACHE_FILE | path exists) {
        print -e (style warn "No cache found. Run: zenix run service scan")
        exit 1
    }

    let cache = (open $service_config.CACHE_FILE)

    if $json {
        $cache | to json
        return
    }

    let services = ($cache | get -o services | default {})
    print $"Last scan: ($cache | get -o scanned_at | default 'unknown')"
    print ""

    if ($services | columns | is-empty) {
        print "(no services cached)"
        return
    }

    $services | columns | each {|skill_name|
        let skill = ($services | get $skill_name)
        let hosts = ($skill | get -o hosts | default {})

        print $"($skill_name) \(mode: ($skill | get -o mode | default 'fastest'))"
        $hosts | columns | each {|host|
            let h = ($hosts | get $host)
            let acc = match ($h | get -o accounts) {
                null => "shared"
                _ => ($h.accounts | str join ", ")
            }
            print $"  ($host): ($h | get -o latency_ms | default '?')ms [($acc)]"
        }
        print ""
    }
    null
}
