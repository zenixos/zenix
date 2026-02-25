#!/usr/bin/env nu
use ./lib/watcher-cron.nu
use ./lib/watcher-sync.nu

# Start the watcher system
export def main [] {
    watcher-cron start
    watcher-sync
    print "watcher started"
}
