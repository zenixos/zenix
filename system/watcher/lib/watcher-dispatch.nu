#!/usr/bin/env nu
# Called by fswatch via xargs: match changed file to watcher and fire

use ./watcher-load.nu

const PATHS_DIR = (path self | path dirname | path join "../data/paths")

export def main [changed_file: string] {
    let watchers = (watcher-load | where type == "path")
    let resolved = (ls $PATHS_DIR | each {|f|
        { name: ($f.name | path basename), target: (^readlink $f.name) }
    })

    let matched = ($resolved | where {|r| $changed_file | str starts-with $r.target })
    if ($matched | is-empty) { return }

    let watcher = ($watchers | where name == ($matched | first | get name))
    if ($watcher | is-empty) { return }

    ^nu ($watcher | first | get script) $changed_file
}
