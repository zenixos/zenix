---
name: work
description: Agent workspace management with jj (NOT git).
---

# work

Agent workspace management using jj workspaces.

## Usage

```bash
# Start work — creates workspace, cd into it
work on 'task description' && cd $WORKSPACE && pwd

# Stack another task on current work
work on 'another task'

# Finish work — merges to main, cd back to project
work done "summary" && cd $PROJECT && pwd

# Clean up
work clean          # dry run — show what would be cleaned
work clean --safe   # clean empty orphans (no workspace @)
work clean --space  # clean empty workspace leftovers

# Push
jj git push
```

## Example

```bash
work on 'fix login bug' && cd $WORKSPACE && pwd
# task: fix login bug
# project: /Users/.../claude-code
# cwd: /Users/.../.workspace/cc-3a880298

# ... do work ...

work done "fixed login validation" && cd $PROJECT && pwd
```

## What Happens

### `work on "task"`

1. Uses `$WORKSPACE` (set by dispatch) or current directory
2. Gets repo root from `$PROJECT` or `.repo_root` file
3. Creates jj workspace lazily (writes `.repo_root` after creation)
4. Creates new commit off main: `[session-id] task`
5. Outputs task/project/cwd summary

### `work done "summary"`

1. Gets change ID from workspace
2. Reads repo root from `.repo_root`
3. Creates merge commit on main
4. Forgets workspace and deletes directory

### `work clean [--safe | --space]`

1. No args: dry run — shows what would be cleaned
2. `--safe`: cleans empty orphan leaves (no workspace @)
3. `--space`: cleans empty workspace leftovers
4. Never touches default@ (safety buffer on main)

## jj Quick Reference

| Task | git | jj |
|------|-----|-----|
| Status | `git status` | `jj status` |
| Diff | `git diff` | `jj diff` |
| Log | `git log` | `jj log` |
| Commit | `git add && git commit` | `jj new -m "msg"` |
| Amend | `git commit --amend` | `jj describe -m "msg"` |
| Push | `git push` | `work clean && jj git push` |

### Critical Difference

```bash
jj describe -m "msg"     # Update CURRENT commit (changes stay here)
jj new -m "msg"          # Create NEW commit (changes stay in parent)
```

## Working with Submodules

Community skills are git submodules with their own jj tracking.

**Edit submodule directly (no workspace needed):**
```bash
cd skills/community/<skill>     # Has its own jj
jj new                          # Work commit in submodule
# ... make changes ...
jj commit -m "description"
jj git push                     # Push to skill's remote
```

**Update submodule pointer (workspace needed):**
```bash
work on 'bump skill'            # Workspace in parent
cd skills/community/<skill>
git pull origin master
cd ..                           # Back to workspace root
work done "bump <skill>"        # Commits new pointer
```

| Task | Where to work |
|------|---------------|
| Edit submodule code | `cd skills/community/<skill>/` (its own jj) |
| Add/remove submodule | Parent workspace (`work on`) |
| Update submodule pointer | Parent workspace (`work on`) |

## Rules for AI

1. **Always `work on` before editing** — creates commit with task description
2. **One workspace per session** — `~/.workspace/<prefix>-<shortid>` (e.g. `cc-a1b2c3d4`), agent spawns here
3. **Stack with `work on` again** — creates child commit
4. **Finish with `work done`** — merges to main
5. **Never `jj abandon`** — escalate to user instead
6. **Submodule edits don't need workspace** — cd into submodule, use its jj
7. **Always use `-m` with `jj squash` and `jj new`** — without it, source commit message is silently dropped
