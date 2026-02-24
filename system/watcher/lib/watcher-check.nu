#!/usr/bin/env nu
# Called by cron for each watcher: run check fn, diff snapshot, fire action

use ./watcher-discover.nu
use ./watcher-engine.nu

export def main [name: string] {
    let config = (watcher-discover discover-all | where name == $name | first)

    match $config.type {
        "check" => {
            let output = (watcher-engine run-check $config.script)
            if (watcher-engine snapshot-diff $config.name $output) {
                watcher-engine snapshot-save $config.name $output
                watcher-engine fire-action $config.script $output
            }
        }
        "cron" => {
            watcher-engine fire-action $config.script ""
        }
    }
}
