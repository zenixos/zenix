#!/usr/bin/env nu
# description: Restart the service daemon

use ./stop.nu
use ./start.nu

# Restart the service daemon
export def main [--port: int = 8900] {
    stop
    sleep 1sec
    start --port $port
}
