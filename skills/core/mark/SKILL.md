---
name: mark
description: Create tasks and lessons. Use mark task/lesson to create, mark X list to list.
---

# mark

## Lesson

```bash
# Create
mark lesson "include session-id" --skill work --when "committing" --because "traceability"

# List
mark lesson list
mark lesson list --skill work
```

**Auto-load:** Skills with `lessons.md` symlink get lessons in context.

```
skills/system/work/
├── lessons.md → ../core/mark/data/Lessons/work.md
└── SKILL.md
```

## Task

```bash
mark task "Add logout button"
mark task "Add logout button" --project ~/app --status active
mark task list
```

## Daily

```bash
mark daily              # today
mark daily 2026-02-18   # specific date
mark daily list         # recent
```

**Auto-load:** Today's daily loaded into agent context on startup.

### Format

```markdown
---
date: 2026-02-18
---

# 2026-02-18

### HH:MM [session-id]
- What was done
- Key decisions

## Notes
- Cross-session context
```

## Data

`data/` → `~/.zenix/data/mark/` → Obsidian vault
