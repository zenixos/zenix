#!/usr/bin/env nu
# Called by cron for each watcher: run check fn, diff snapshot, fire action

use ./watcher-discover.nu

const SNAPSHOT_DIR = (path self | path dirname | path join "../data")

def snapshot-file [name: string] {
    if not ($SNAPSHOT_DIR | path exists) { mkdir $SNAPSHOT_DIR }
    [$SNAPSHOT_DIR $"($name).last"] | path join
}

def snapshot-changed [name: string, new_output: string] {
    let file = (snapshot-file $name)
    if not ($file | path exists) { return true }
    ($new_output | str trim) != (open $file --raw | str trim)
}

def run-check [script: string] {
    let mod_name = ($script | path basename | str replace ".nu" "")
    ^nu -c $"use ($script); ($mod_name) check" | str trim
}

export def main [name: string] {
    let config = (watcher-discover discover-all | where name == $name | first)

    match $config.type {
        "check" => {
            let output = (run-check $config.script)
            if (snapshot-changed $config.name $output) {
                $output | save -f (snapshot-file $config.name)
                ^nu $config.script $output
            }
        }
        "cron" => { ^nu $config.script }
    }
}
