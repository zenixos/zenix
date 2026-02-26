#!/usr/bin/env nu
# description: Discover services from Tailscale peers

use lib/style.nu
use lib/service-scan.nu

export def main [] {
    let result = (service-scan refresh-cache)

    if $result.error? != null {
        print -e (style err $result.error)
        exit 1
    }

    match ($result.count > 0) {
        true => (print (style ok $"Cache updated: ($result.count) service\(s)"))
        _ => (print (style warn "No services found"))
    }
}
