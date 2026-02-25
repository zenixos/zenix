#!/usr/bin/env nu
# Called by _reconcile cron every minute: sync all watchers

use ./watcher-load.nu
use ./watcher-cron.nu
use ./watcher-path.nu

export def main [] {
    let watchers = (watcher-load)
    watcher-cron $watchers
    watcher-path $watchers
}
