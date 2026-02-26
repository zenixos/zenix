#!/usr/bin/env nu
# description: List cached services

use lib/style.nu

def cache-file [] { $env.ZENIX_ROOT | path join "data/service/cache/services.yaml" }

# List cached services
export def main [--json] {
    if not ((cache-file) | path exists) {
        print -e (style warn "No cache found. Run: zenix run service scan")
        exit 1
    }

    let cache = (open (cache-file))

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
            let acc = match ($h | get -o accounts | default null) {
                null => "shared"
                _ => ($h.accounts | str join ", ")
            }
            print $"  ($host): ($h | get -o latency_ms | default '?')ms [($acc)]"
        }
        print ""
    }
    null
}
