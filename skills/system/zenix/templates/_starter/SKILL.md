---
name: {{name}}
description: TODO: Add description
---

# {{name}}

TODO: Describe what this skill does.

## Usage

```bash
zenix {{name}}              # Default command (scripts/{{name}}.sh)
zenix {{name}} <cmd>        # Run command (scripts/{{name}}-<cmd>.sh)
```

## Commands

TODO: Document commands here.

---

## Structure

| Folder | What to put here |
|--------|------------------|
| `scripts/` | Commands. Use `{{name}}-<cmd>.sh` pattern for auto-discovery. |
| `lib/` | Shared functions. Source with `source "$SKILL_DIR/lib/x.sh"`. |
| `agents/` | Agent definitions (`.md` with frontmatter). |
| `hooks/` | Lifecycle hooks. Edit `settings.yaml`, hooks auto-rebuild. |
| `config/` | YAML configs. Read with `yq '.key' "$SKILL_DIR/config/settings.yaml"`. |
| `templates/` | File templates for generation. |
| `watchers/` | Auto-discovered by watcher skill. Define fswatch/cron triggers. |
| `data/` | Symlink to `~/.zenix/data/{{name}}/`. Gitignored. |

## Script Convention

Commands are auto-discovered from `scripts/` using the pattern:

```
scripts/{{name}}.sh         →  zenix {{name}}           (default)
scripts/{{name}}-list.sh    →  zenix {{name}} list
scripts/{{name}}-create.sh  →  zenix {{name}} create
```

Scripts without the `{{name}}-` prefix are internal helpers (not exposed).

Add description via frontmatter:
```bash
#!/bin/bash
# ---
# description: List all items
# ---
```
