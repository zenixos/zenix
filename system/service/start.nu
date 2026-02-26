#!/usr/bin/env nu
# description: Start the service daemon

use lib/style.nu
use lib/service-config.nu

const SKILL_DIR = (path self | path dirname)

def is-alive [pid: string] {
    (do { ^kill -0 ($pid | into int) } | complete).exit_code == 0
}

# Start the service daemon
export def main [--port: int = 8900] {
    mkdir ($service_config.PID_FILE | path dirname)

    # Check if already running
    if ($service_config.PID_FILE | path exists) {
        let pid = (open $service_config.PID_FILE | str trim)
        if (is-alive $pid) {
            print $"(style warn 'already running') \(PID: ($pid))"
            return
        }
        rm -f $service_config.PID_FILE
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
    let launch = $"ZENIX_ROOT=($env.ZENIX_ROOT) nohup http-nu :($port) -I ($lib_dir) -I ($system_dir) ($handler) > ($service_config.LOG_FILE) 2>&1 & echo $!"
    let pid = (bash -c $launch | str trim)

    sleep 1sec

    if (is-alive $pid) {
        $pid | save -f $service_config.PID_FILE
        print $"(style ok 'started') \(PID: ($pid), port: ($port))"
    } else {
        print -e (style err "failed to start")
        print -e $"Check log: ($service_config.LOG_FILE)"
        exit 1
    }
}
