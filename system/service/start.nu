#!/usr/bin/env nu
# description: Start the service daemon

use lib/style.nu

const SKILL_DIR = (path self | path dirname)

def pid-file [] { $env.ZENIX_ROOT | path join "data/service/server.pid" }
def log-file [] { $env.ZENIX_ROOT | path join "data/service/server.log" }

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Start the service daemon
export def main [--port: int = 8900] {
    mkdir ($env.ZENIX_ROOT | path join "data/service")

    # Check if already running
    if ((pid-file) | path exists) {
        let pid = (open (pid-file) | str trim)
        if (is-alive $pid) {
            print $"(style warn 'already running') \(PID: ($pid))"
            return
        }
        rm -f (pid-file)
    }

    if (which http-nu | is-empty) {
        print -e "http-nu not found. Install: brew install cablehead/tap/http-nu"
        exit 1
    }

    print $"Starting zenix-service on port ($port)..."

    # Launch via shell for proper backgrounding + PID capture
    let lib_dir = ($SKILL_DIR | path join "lib")
    let system_dir = ($env.ZENIX_ROOT | path join "system")
    let handler = ($lib_dir | path join "service-handler.nu")
    let launch = $"ZENIX_ROOT=($env.ZENIX_ROOT) nohup http-nu :($port) -I ($lib_dir) -I ($system_dir) ($handler) > (log-file) 2>&1 & echo $!"
    let pid = (bash -c $launch | str trim)

    sleep 1sec

    if (is-alive $pid) {
        $pid | save -f (pid-file)
        print $"(style ok 'started') \(PID: ($pid), port: ($port))"
    } else {
        print -e (style err "failed to start")
        print -e $"Check log: (log-file)"
        exit 1
    }
}
