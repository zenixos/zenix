#!/usr/bin/env nu
# description: Show service status

use lib/style.nu
use lib/service-config.nu
use lib/service-discover.nu
use lib/service-auth.nu


def status-badge [active: bool] {
    match $active { true => (style ok "active"), _ => (style warn "inactive") }
}

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Show service status
export def main [] {
    # Daemon status
    let daemon_active = if ($service_config.PID_FILE | path exists) {
        let pid = (open $service_config.PID_FILE | str trim)
        let alive = (is-alive $pid)
        print $"daemon: (status-badge $alive) (if $alive { $'PID: ($pid)' } else { '(stale PID)' })"
        $alive
    } else {
        print $"daemon: (status-badge false)"
        false
    }

    # Port check
    if (which lsof | is-not-empty) {
        let port_bound = (do { ^lsof -i $":($service_config.PORT)" } | complete).exit_code == 0
        print $"port: (status-badge $port_bound) ($service_config.PORT)"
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
