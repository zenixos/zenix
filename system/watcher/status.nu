#!/usr/bin/env nu
# description: Show watcher status

use ./lib/watcher-discover.nu
use ./lib/watcher-cron.nu
use ~/zenix/lib/style.nu

def snapshot-time [name: string] {
    let file = ([(watcher-discover snapshot-dir) $"($name).last"] | path join)
    if ($file | path exists) {
        ls $file | first | get modified | format date "%Y-%m-%d %H:%M"
    } else { "" }
}

export def main [] {
    let watchers = (watcher-discover discover-all)
    if ($watchers | is-empty) { print "No watchers found."; return }

    let cron_entries = (watcher-cron read-cron)
    let reconcile_active = ($cron_entries | any {|l| $l | str contains "# watcher:_reconcile" })
    let status_label = if $reconcile_active { style ok "active" } else { style err "inactive" }
    print $"scheduler: ($status_label)"

    $watchers | each {|w|
        let active = ($cron_entries | any {|l| $l | str contains $"# watcher:($w.name)" })
        let status = if $active { style ok "active" } else { style warn "inactive" }
        { name: $w.name, type: $w.type, status: $status, last_snapshot: (snapshot-time $w.name) }
    }
}
