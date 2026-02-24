# Watcher engine: snapshot diff, dispatch, file watch reconciliation

use ./watcher-discover.nu

const ZMX_SESSION = "watcher"

# ── Snapshot ──

export def snapshot-diff [name: string, new_output: string] {
    let dir = (watcher-discover snapshot-dir)
    if not ($dir | path exists) { mkdir $dir }
    let file = ([$dir $"($name).last"] | path join)
    if not ($file | path exists) { return true }
    ($new_output | str trim) != (open $file --raw | str trim)
}

export def snapshot-save [name: string, output: string] {
    let dir = (watcher-discover snapshot-dir)
    if not ($dir | path exists) { mkdir $dir }
    $output | save -f ([$dir $"($name).last"] | path join)
}

# ── Dispatch ──

export def run-check [script: string] {
    let mod_name = ($script | path basename | str replace ".nu" "")
    ^nu -c $"use ($script); ($mod_name) check" | str trim
}

export def fire-action [script: string, data: string] {
    if ($data | is-empty) { ^nu $script } else { ^nu $script $data }
}

# ── File watch (zmx + job spawn) ──

export def reconcile-file [watchers: list] {
    let path_watchers = ($watchers | where type == "path")
    if ($path_watchers | is-empty) { return }

    # ensure zmx session
    let running = try { ^zmx list --short | lines } catch { [] }
    if $ZMX_SESSION not-in $running { ^zmx new $ZMX_SESSION "nu" }

    # kill all existing watcher jobs
    try { ^zmx send $ZMX_SESSION "job list | where tag =~ '^watcher-' | get id | each {|id| job kill $id }" } catch { }

    # respawn all
    for w in $path_watchers {
        let path = ($w.path | path expand)
        let tag = $"watcher-($w.name)"
        let cmd = $"job spawn --tag \"($tag)\" { watch ($path) {|op, file| ^nu ($w.script) $file } }"
        ^zmx send $ZMX_SESSION $cmd
    }
}
