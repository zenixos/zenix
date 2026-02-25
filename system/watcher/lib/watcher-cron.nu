# Crontab management for watchers

const MARKER = "# watcher:"
const META_MARKER = "# watcher:_sync"
const NU_BIN = "/opt/homebrew/bin/nu"
const CHECK_SCRIPT = (path self | path dirname | path join "watcher-check.nu")
const SYNC_SCRIPT = (path self | path dirname | path join "watcher-sync.nu")

export def read-cron [] { try { ^crontab -l | lines } catch { [] } }
export def override-cron [lines: list<string>] { $lines | str join "\n" | ^crontab - }
export def not-watcher [line: string] { not ($line | str contains $MARKER) }
export def is-sync [line: string] { $line | str contains $META_MARKER }

# Install _sync meta cron entry (idempotent)
export def start [] {
    let existing = (read-cron)
    if ($existing | any {|l| is-sync $l }) { return }
    let entry = $"* * * * * ($NU_BIN) ($SYNC_SCRIPT)  ($META_MARKER)"
    override-cron ($existing | append $entry)
}

# Strip all watcher cron entries, re-add from current watchers
export def main [watchers: list] {
    let kept = (read-cron | where {|l| (not-watcher $l) or (is-sync $l) })
    let entries = ($watchers
        | where {|w| $w.type in ["check" "cron"] }
        | each {|w| $"($w.cron) ($NU_BIN) ($CHECK_SCRIPT) ($w.name)  ($MARKER)($w.name)" })
    override-cron ($kept | append $entries)
}
