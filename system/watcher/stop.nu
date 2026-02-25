#!/usr/bin/env nu
# description: Stop the watcher system

use ./lib/watcher-cron.nu

export def main [] {
    let kept = (watcher-cron read-cron | where {|l| watcher-cron not-watcher $l })
    watcher-cron override-cron $kept
    try { ^zmx kill zenix-watcher } catch { }
    print "watcher stopped"
}
