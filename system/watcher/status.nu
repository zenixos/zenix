#!/usr/bin/env nu
# description: Show watcher status

use ./lib/watcher-load.nu
use ./lib/watcher-cron.nu
use ~/zenix/lib/style.nu

const SNAPSHOT_DIR = (path self | path dirname | path join "data/snapshots")

def snapshot-time [name: string] {
    let file = ([$SNAPSHOT_DIR $"($name).last"] | path join)
    if ($file | path exists) {
        ls $file | first | get modified | format date "%Y-%m-%d %H:%M"
    } else { "" }
}

export def main [] {
    let watchers = (watcher-load)
    if ($watchers | is-empty) { print "No watchers found."; return }

    let cron_entries = (watcher-cron read-cron)
    let zmx_sessions = try { ^zmx list --short | lines } catch { [] }
    let reconcile_active = ($cron_entries | any {|l| watcher-cron is-reconcile $l })
    let fswatch_active = ("zenix-watcher" in $zmx_sessions)
    let status_label = if $reconcile_active { style ok "active" } else { style err "inactive" }
    print $"scheduler: ($status_label)"

    $watchers | each {|w|
        let active = match $w.type {
            "path" => $fswatch_active
            _ => ($cron_entries | any {|l| $l | str contains $"# watcher:($w.name)" })
        }
        let status = if $active { style ok "active" } else { style warn "inactive" }
        { name: $w.name, type: $w.type, status: $status, last_snapshot: (snapshot-time $w.name) }
    }
}
