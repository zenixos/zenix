# Crontab management for watchers

const MARKER = "# watcher:"
const META_MARKER = "# watcher:_reconcile"
const NU_BIN = "/opt/homebrew/bin/nu"

export def read-cron [] {
    try { ^crontab -l | lines } catch { [] }
}

# Reconcile cron entries: keep non-watcher + _reconcile, replace watcher entries
export def reconcile-cron [watchers: list, check_script: string] {
    let existing = try { ^crontab -l | lines } catch { [] }

    let kept = ($existing | where {|l|
        (not ($l | str contains $MARKER)) or ($l | str contains $META_MARKER)
    })

    let new_entries = ($watchers
        | where {|w| $w.type in ["check" "cron"] }
        | each {|w| $"($w.cron) ($NU_BIN) ($check_script) ($w.name)  ($MARKER)($w.name)" })

    $kept | append $new_entries | str join "\n" | ^crontab -
}

# Install _reconcile meta cron entry (idempotent)
export def install-reconcile [reconcile_script: string] {
    let existing = try { ^crontab -l | lines } catch { [] }
    if ($existing | any {|l| $l | str contains $META_MARKER }) { return }
    let entry = $"* * * * * ($NU_BIN) ($reconcile_script)  ($META_MARKER)"
    $existing | append $entry | str join "\n" | ^crontab -
}

# Remove all watcher cron entries (including _reconcile)
export def uninstall-all [] {
    let existing = try { ^crontab -l | lines } catch { [] }
    let kept = ($existing | where {|l| not ($l | str contains $MARKER) })
    $kept | str join "\n" | ^crontab -
}
