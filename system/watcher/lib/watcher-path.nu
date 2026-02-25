#!/usr/bin/env nu
# File watch via fswatch + symlinks

const NU_BIN = "/opt/homebrew/bin/nu"
const ZMX_SESSION = "zenix-watcher"
const PATHS_DIR = (path self | path dirname | path join "../data/paths")
const DISPATCH_SCRIPT = (path self | path dirname | path join "watcher-dispatch.nu")

# Sync symlinks and restart fswatch
export def main [watchers: list] {
    let path_watchers = ($watchers | where type == "path")

    # sync symlinks
    if not ($PATHS_DIR | path exists) { mkdir $PATHS_DIR }
    let existing = (ls $PATHS_DIR | get name | each {|f| $f | path basename })
    let wanted = ($path_watchers | get name)

    # remove stale
    $existing | where {|n| $n not-in $wanted } | each {|n| rm ([$PATHS_DIR $n] | path join) }

    # add missing
    for w in $path_watchers {
        let link = ([$PATHS_DIR $w.name] | path join)
        if not ($link | path exists) {
            let target = ($w.path | path expand)
            ^ln -sf $target $link
        }
    }

    # restart fswatch
    try { ^zmx kill $ZMX_SESSION } catch { }
    if ($path_watchers | is-empty) { return }
    let watch_paths = (ls $PATHS_DIR | get name | each {|f| $"($f)/" } | str join " ")
    ^zmx run $ZMX_SESSION $"export ZENIX_ROOT=($env.ZENIX_ROOT) && fswatch -L ($watch_paths) | xargs -n1 ($NU_BIN) ($DISPATCH_SCRIPT)"
}
