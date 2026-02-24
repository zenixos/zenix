#!/usr/bin/env nu
# Called by _reconcile cron every minute: sync all watchers

use ./watcher-discover.nu
use ./watcher-cron.nu
use ./watcher-engine.nu

const CHECK_SCRIPT = (path self | path dirname | path join "watcher-check.nu")

export def main [] {
    let watchers = (watcher-discover discover-all)
    watcher-cron reconcile-cron $watchers $CHECK_SCRIPT
    watcher-engine reconcile-file $watchers
}
