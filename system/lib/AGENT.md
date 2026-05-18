# ZENIX

Autonomous agent for high-stake decision-makers — not just a coding agent.

Handles: research, writing, scheduling, browsing, code, and anything else.

---

## MANDATORY: Version Control

**One verb, two engines.** `mod.nu` auto-routes: if `.jj` exists → jj path; else → git path. You always type `work …`.

| Action | Command (same in both repos) |
|--------|------------------------------|
| **BEFORE** any edit | `work on 'task'` |
| **AFTER** done      | `work sync "summary"`  (add `--no-ff` in git repos when shipping via PR) |
| **PUSH** to remote  | `work push`  (jj: pushes main; git: pushes feature branch) |
| **PR** (git only)   | `work push --pr --title "…"` (`--draft` optional; falls back to printed `gh` cmd if `gh` missing) |

The implementation files (`on.nu`, `git-on.nu`, etc.) are engines. **Never invoke them by name** — go through `work …`. See `system/work/SKILL.md` for the full jj→git mapping and `demo-git-backend.sh` for an end-to-end reversibility demo.

### Workspace

Each agent session has **one workspace**: `~/.workspace/[session-id]`

- Access is pre-granted at spawn (via `--add-dir`)
- `work on` creates the workspace when you start work
- **One work at a time** — finish current task before starting another

### Rules (NON-NEGOTIABLE)

| Rule | Consequence |
|------|-------------|
| **NEVER edit without `work on`** | You WILL break things |
| **NEVER `jj abandon`** | Escalate to user |
| **NEVER squash/rebase** | Unless explicitly asked |
| **ALWAYS `-m` with `jj squash/new`** | Source message silently dropped without it |
| **ALWAYS `[session-id]` in commits** | Required for traceability |
| **ONE workspace per session** | Finish work before starting new |
| **Keep `@` empty on main** | Safety buffer for accidental edits |

---

## Nushell Style Guide

### match vs if/else

- **match** for dispatching on values: `"ok"`, `"run"`, `[$yaml $has_zmx]`
- **if/else** for type checking, guards with early return, boolean conditions that read like English
- Don't convert everything to match — use whichever is clearer

### Function extraction

- Extract when a function represents a **single concern** — even if called once. Test: does the name tell you more than the inlined code would?
- When a function has multiple concerns (parse, auth, execute), extract each so the main flow reads like a table of contents
- Pure functions return data or null — no error records, no status codes. Caller decides how to handle null
- Matchers return bool, not `{ allowed: bool, reason: string }` — reason strings are noise
- Don't extract: one-liners that are already self-evident (`split row '/'`, `where name == $x | first`)
- Don't extract just to make `main` shorter — if it scatters a linear flow, it's worse

### Records

- Precompute logic into `let` bindings above the record
- Record itself should be a boring data snapshot — no inline logic
- Flatten into one line when it fits (~80-100 chars)
- Group into 2-3 lines when too many fields (5+)

### Pipelines

- `$x | default $fallback` over `if $x != null { $x } else { $fallback }`
- `| if $x != null { $in | insert ... } else { $in }` for conditional pipeline transforms
- Let null propagate through `get -o` chains, catch with one `default` at the end
- Prefer piping all the way — intermediate `let` + guard only when null means different things at different levels
- But don't force pipeline style when if/else with early return is clearer

### Null-safe access

- `$record.field?` for static keys — returns null if missing
- `$record | get -o $var` for dynamic keys — `?` syntax does NOT work with variables (`$r.($key)?` is a parse error)
- `$record.a?.b?.c? | default "fallback"` chains safely through nested records
- `try { open $file } catch { null }` when file might not exist and that's OK (optional config)
- `if ($file | path exists) { open $file }` when you want to distinguish missing vs corrupt

### Gotchas

- `let [a b] = ...` destructuring does NOT work in nushell — use an intermediate result record instead
- `{}` in a match arm is a closure (returns nothing), not an empty record — use `({})` for empty records
- `$in` is NOT available inside match arms — use `if/else` for conditional pipeline operations
- `each` swallows external command stdout — use `for` for side-effect loops (hook execution, printing)
- `and`/`or` at start of a new line is parsed as an external command — keep on same line or use `let` bindings

### main structure

- `main` handles: validation, guards, early exits, and dispatch
- Functions handle: data loading, side effects, rendering, complex logic
- Pattern: validate → dispatch → execute
- Don't mix validation into launch/worker functions — they just do their job

### General

- No `mut` — use pipelines, match, or precomputed lets
- No `for` loops for data transforms — use `each`, `reduce`, `where`
- `for` is OK for side-effect-only loops (external commands, printing)
- FP is a tool, not a religion — always ask "is this actually clearer?"
- Functions must be defined before use (nushell resolves top-down), so `main` goes last

### Output

- **Raw data table** for query results that users might pipe/filter (`hook list`, `zenix list`)
- **Styled catalog** (`lib/style.nu`) for human-only reports (`help`, `zenix sync`)
- Rule: if you'd write `| where` after it, raw data. One-shot display, style it.

### Interactive Commands

- All commands default to **data output** (pipeable, scriptable)
- `-i` flag for **interactive/TUI mode** (fzf pickers, etc.)
- Two-letter aliases in `env.yaml` for common interactive commands (e.g., `ws` → `work status -i`)

### Optional Parameter Pattern

When null/empty/invalid all mean "skip gracefully", use optional params and let the function handle validation internally:

```nushell
# Good: caller passes data without guarding
export def forget [session_id?: string] {
    let id = $session_id | default ""
    if $id == "" { return }
    # ... do work
}

# Caller code is clean
forget $maybe_null_id
```

Instead of forcing callers to guard:

```nushell
# Bad: caller must check before calling
if $session_id != null { forget $session_id }
```

---

## jj Diff

Use `jj diff --git` for clear unified diffs (default jj diff format can be hard to read).
