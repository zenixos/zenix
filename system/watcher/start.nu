#!/usr/bin/env nu
use ./lib/watcher-cron.nu
use ./lib/watcher-reconcile.nu

# Start the watcher system
export def main [] {
    watcher-cron start
    watcher-reconcile
    print "watcher started"
}
