#!/usr/bin/env nu
# cron: */30 8-22 * * *

# Periodic heartbeat for time-based tasks
export def main [] {
    let time = (date now | format date "%Y-%m-%d %H:%M %Z")
    ^agent template heartbeat $"Heartbeat. Current time: ($time)"
}
