#!/usr/bin/env nu
use ./lib/watcher-cron.nu

# Stop the watcher system
export def main [] {
    let kept = (watcher-cron read-cron | where {|l| watcher-cron not-watcher $l })
    watcher-cron override-cron $kept
    try { ^zmx kill zenix-path-watcher } catch { }
    print "watcher stopped"
}
