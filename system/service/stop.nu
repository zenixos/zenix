#!/usr/bin/env nu
# description: Stop the service daemon

use lib/style.nu
use lib/service-config.nu

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Stop the service daemon
export def main [] {
    if not ($service_config.PID_FILE | path exists) {
        print (style warn "not running")
        return
    }

    let pid = (open $service_config.PID_FILE | str trim)
    if not (is-alive $pid) {
        print (style warn "not running (stale PID file)")
        rm -f $service_config.PID_FILE
        return
    }

    print $"Stopping zenix-service \(PID: ($pid))..."
    ^kill ($pid | into int)

    # Wait for graceful shutdown (5s)
    for _ in 0..9 {
        if not (is-alive $pid) {
            rm -f $service_config.PID_FILE
            print (style ok "stopped")
            return
        }
        sleep 500ms
    }

    print (style warn "forcing shutdown...")
    do { ^kill -9 ($pid | into int) } | complete
    rm -f $service_config.PID_FILE
    print (style ok "stopped (forced)")
}
