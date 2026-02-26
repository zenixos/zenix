#!/usr/bin/env nu
# description: Discover services from Tailscale peers

use lib/style.nu
use lib/service-scan.nu

export def main [] {
    print "Scanning Tailscale peers for services..."
    let result = (service-scan refresh-cache)

    if $result == null {
        print -e (style err "tailscale not installed")
        exit 1
    }

    for host in $result.hosts { print $"  ($host): probed" }

    match ($result.count > 0) {
        true => (print (style ok $"Cache updated: ($result.count) service\(s)"))
        _ => (print (style warn "No services found"))
    }
}
