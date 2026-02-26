#!/usr/bin/env nu
# description: Show service status

use lib/style.nu
use ./lib/service-discover.nu
use ./lib/service-auth.nu

const PORT = 8900

def pid-file [] { $env.ZENIX_ROOT | path join "data/service/server.pid" }

def status-badge [active: bool] {
    match $active { true => (style ok "active"), _ => (style warn "inactive") }
}

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Show service status
export def main [] {
    # Daemon status
    let daemon_active = if ((pid-file) | path exists) {
        let pid = (open (pid-file) | str trim)
        let alive = (is-alive $pid)
        print $"daemon: (status-badge $alive) (if $alive { $'PID: ($pid)' } else { '(stale PID)' })"
        $alive
    } else {
        print $"daemon: (status-badge false)"
        false
    }

    # Port check
    if (which lsof | is-not-empty) {
        let port_bound = (do { ^lsof -i $":($PORT)" } | complete).exit_code == 0
        print $"port: (status-badge $port_bound) ($PORT)"
    }

    # Tailscale
    try {
        let hostname = (service-auth get-hostname)
        print $"tailscale: (style ok 'connected') ($hostname)"
    } catch {
        print $"tailscale: (style warn 'not connected')"
    }

    # Hosted skills
    print ""
    print "Hosted skills:"
    let skills = (service-discover)
    if ($skills | is-empty) {
        print "  (none)"
    } else {
        for s in $skills {
            let acc = match $s.accounts {
                null => "shared"
                _ => ($s.accounts | str join ", ")
            }
            print $"  ($s.name): mode=($s.mode) [($acc)]"
        }
    }
}
