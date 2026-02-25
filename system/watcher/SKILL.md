---
name: watcher
description: Auto-discovery watcher system for file, scheduled, and API triggers.
---

# Watcher

## Commands

```
watcher list              # discovered watchers
watcher status            # scheduler + per-watcher status
watcher start             # install cron scheduler, start file watches
watcher stop              # remove all cron entries, kill file watches
```

## Watcher Types

### path — file watcher

Watches a directory for file changes via fswatch.

```nu
#!/usr/bin/env nu
# path: ~/Documents/notes/

export def main [file: string] {
    print $"changed: ($file)"
}
```

Frontmatter:
- `path` (required): directory to watch

Script interface:
- `main [file: string]`: called with the changed file path

### check — poll + diff

Runs a check function on schedule, diffs output against last snapshot, fires main only when changed.

```nu
#!/usr/bin/env nu
# cron: */5 * * * *

export def check [] {
    # return current state (string output)
    http get https://api.example.com/status | get count | into string
}

export def main [data: string] {
    print $"status changed: ($data)"
}
```

Frontmatter:
- `cron` (optional): cron expression, default `*/5 * * * *`

Script interface:
- `check []`: returns current state as string
- `main [data: string]`: called with new state when it differs from snapshot

### cron — blind schedule

Runs main on a cron schedule. No check, no diff.

```nu
#!/usr/bin/env nu
# cron: 0 9 * * *

export def main [] {
    print "good morning"
}
```

Frontmatter:
- `cron` (required): cron expression

Script interface:
- `main []`: called on schedule, no arguments

## Type Detection

Inferred from script content:
- Has `path:` frontmatter → **path**
- Has `export def check` → **check**
- Has only `cron:` frontmatter → **cron**

## Discovery

Watchers are auto-discovered from: `{ZENIX_ROOT}/*/*/watchers/*.nu`

Any skill can add watchers by placing scripts in its `watchers/` directory.

## State

```
data/watcher/
  paths/        # symlinks for file watchers: {name} → watched dir
  snapshots/    # check watcher snapshots: {name}.last
```

## Architecture

- **cron**: system crontab manages check/cron watchers
- **fswatch**: single process in zmx watches all path watcher symlinks
- **_reconcile**: meta-cron entry runs every minute, re-discovers and syncs everything
