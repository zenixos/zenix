#!/usr/bin/env nu
# Called by _reconcile cron every minute: sync all watchers

use ./watcher-discover.nu
use ./watcher-cron.nu

export def main [] {
    let watchers = (watcher-discover discover-all)
    watcher-cron reconcile-cron $watchers
    watcher-cron reconcile-file $watchers
}
