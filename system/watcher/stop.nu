#!/usr/bin/env nu
# description: Stop the watcher system

use ./lib/watcher-cron.nu

export def main [] {
    watcher-cron uninstall-all
    try { ^zmx kill watcher } catch { }
    print "watcher stopped"
}
