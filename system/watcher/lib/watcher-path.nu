# File watch via nushell watch — single zmx session

const ZMX_SESSION = "zenix-path-watcher"
const STATE_FILE = (path self | path dirname | path join "../data/paths.last")

def is-running [] { $ZMX_SESSION in (try { ^zmx list --short | lines } catch { [] }) }

export def main [watchers: list] {
    let path_watchers = ($watchers | where type == "path")
    let wanted = ($path_watchers | each {|w| $"($w.name):($w.path):($w.script)" } | sort | str join "\n")
    let current = if ($STATE_FILE | path exists) { open $STATE_FILE --raw | str trim } else { "" }

    if $wanted == $current and (is-running) { return }

    try { ^zmx kill $ZMX_SESSION } catch { }
    $wanted | save -f $STATE_FILE

    if ($path_watchers | is-empty) { return }

    let cmds = ($path_watchers | each {|w|
        let path = ($w.path | path expand)
        $"nu -c 'watch ($path) {|op, file| ^nu ($w.script) $file}' &"
    } | str join "\n")

    ^zmx run $ZMX_SESSION $"($cmds)\nwait"
}
