#!/usr/bin/env nu
# description: Stop the service daemon

use lib/style.nu

def pid-file [] { $env.ZENIX_ROOT | path join "data/service/server.pid" }

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Stop the service daemon
export def main [] {
    if not ((pid-file) | path exists) {
        print (style warn "not running")
        return
    }

    let pid = (open (pid-file) | str trim)
    if not (is-alive $pid) {
        print (style warn "not running (stale PID file)")
        rm -f (pid-file)
        return
    }

    print $"Stopping zenix-service \(PID: ($pid))..."
    ^kill ($pid | into int)

    # Wait for graceful shutdown (5s)
    for _ in 0..9 {
        if not (is-alive $pid) {
            rm -f (pid-file)
            print (style ok "stopped")
            return
        }
        sleep 500ms
    }

    print (style warn "forcing shutdown...")
    do { ^kill -9 ($pid | into int) } | complete
    rm -f (pid-file)
    print (style ok "stopped (forced)")
}
