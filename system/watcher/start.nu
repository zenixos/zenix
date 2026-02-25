#!/usr/bin/env nu
# description: Start the watcher system

use ./lib/watcher-cron.nu
use ./lib/watcher-reconcile.nu

export def main [] {
    watcher-cron install-reconcile
    watcher-reconcile
    print "watcher started"
}
