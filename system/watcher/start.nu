#!/usr/bin/env nu
# description: Start the watcher system

use ./lib/watcher-discover.nu
use ./lib/watcher-cron.nu
use ./lib/watcher-engine.nu

const LIB_DIR = (path self | path dirname | path join "lib")

export def main [] {
    let watchers = (watcher-discover discover-all)
    let check_script = ($LIB_DIR | path join "watcher-check.nu")
    let reconcile_script = ($LIB_DIR | path join "watcher-reconcile.nu")

    watcher-cron install-reconcile $reconcile_script
    watcher-cron reconcile-cron $watchers $check_script
    watcher-engine reconcile-file $watchers

    print "watcher started"
}
