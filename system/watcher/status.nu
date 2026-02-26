#!/usr/bin/env nu
use ./lib/watcher-load.nu
use ./lib/watcher-cron.nu
use lib/style.nu

const SNAPSHOT_DIR = (path self | path dirname | path join "data/snapshots")

def status-badge [active: bool] {
    match $active { true => (style ok "active"), _ => (style warn "inactive") }
}

def snapshot-time [name: string] {
    let file = ([$SNAPSHOT_DIR $"($name).last"] | path join)
    if ($file | path exists) {
        ls $file | first | get modified | format date "%Y-%m-%d %H:%M"
    } else { "" }
}

# Show watcher status
export def main [] {
    let watchers = (watcher-load)
    if ($watchers | is-empty) { print "No watchers found."; return }

    let cron_entries = (watcher-cron read-cron)
    let path_active = "zenix-watcher" in (try { ^zmx list --short | lines } catch { [] })

    $cron_entries
    | any {|l| watcher-cron is-sync $l }
    | status-badge $in
    | $"scheduler: ($in)"
    | print

    $watchers | each {|w|
        let active = match $w.type {
            "path" => $path_active
            _ => ($cron_entries | any {|l| $l | str contains $"# watcher:($w.name)" })
        }
        { name: $w.name, type: $w.type, status: (status-badge $active), last_snapshot: (snapshot-time $w.name) }
    }
}
