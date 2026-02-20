# RFC: ZENIX Skill Conventions v2

> Convention over Configuration for the ZENIX skill system

## Overview

Standardize skill structure following "convention over configuration" principles. Eliminate boilerplate, enable auto-discovery, make creating new skills effortless.

## Current Pain Points

| Issue | Current State | Impact |
|-------|---------------|--------|
| Manual `SKILL_DIR` | Each `run` file sets `SKILL_DIR` manually | Boilerplate, inconsistent |
| Manual commands | Case statements route to `scripts/` | Duplication, error-prone |
| Duplicate templates | Starter template in `zenix/templates/` | Two places to update |
| No auto-hooks | Hooks must be built manually | Stale settings.json |

---

## Finalized Conventions

### 1. Dynamic SKILL_DIR Enrollment

**Location**: `~/.zenix/env` (root env file)

**How it works**: The existing loop that sources skill env files is enhanced to set `SKILL_DIR` before sourcing each one:

```zsh
for _skill_env in "$ZENIX_ROOT"/skills/*/*/env(N); do
    [[ -f "$_skill_env" ]] || continue
    ! head -3 "$_skill_env" | grep -q '^# @ignore' || continue

    # Auto-set SKILL_DIR before sourcing
    SKILL_DIR="$(dirname "$_skill_env")"
    export SKILL_DIR

    # Also export <NAME>_DIR for cross-skill reference
    _skill_name=$(basename "$SKILL_DIR")
    _var_name="${(U)_skill_name}"         # uppercase (zsh syntax)
    _var_name="${_var_name//-/_}_DIR"     # hyphen→underscore, add _DIR
    export "$_var_name"="$SKILL_DIR"

    source "$_skill_env"
done
```

**Result**:
- Every skill's `env` file can use `$SKILL_DIR` directly
- Cross-skill access via `$MEMORY_DIR`, `$BROWSER_DIR`, etc.
- No boilerplate in individual skills
- Dynamic: works as skills are added/removed

---

### 2. Auto-Discovered Commands

**Pattern**: `<skill>-<cmd>.sh`

Commands are auto-detected from `scripts/` using the skill name as prefix:

```
scripts/
├── memory-search.sh    # → zenix memory search  ✓ detected
├── memory-recall.sh    # → zenix memory recall  ✓ detected
├── memory.sh           # → zenix memory         ✓ default command
├── helper.sh           # internal               ✗ not exposed
└── utils.sh            # internal               ✗ not exposed
```

**Detection rule**:
- `scripts/<skill>-<cmd>.sh` → `zenix <skill> <cmd>`
- `scripts/<skill>.sh` → `zenix <skill>` (default, no args)
- Anything without the `<skill>-` prefix → internal, not exposed

**Benefits**:
- Self-documenting file names
- Grep-friendly: `grep -r "memory-" scripts/`
- No underscore magic convention
- Clear when browsing files

---

### 3. File Naming Conventions

**ALL CAPS = project-level meta files**

| File | Case | Reasoning |
|------|------|-----------|
| `SKILL.md` | CAPS | Primary doc (like README) |
| `CLAUDE.md` | CAPS | AI context |
| `README.md` | CAPS | Standard |
| `LICENSE` | CAPS | Standard |
| `CHANGELOG.md` | CAPS | Standard |
| `agents/*.md` | lower | Content files |
| `templates/*.md` | lower | Content files |
| `hooks/settings.yaml` | lower | Config file |
| `config/*.yaml` | lower | Config files |

**Rule**: Describes the project/skill itself → CAPS. Content or config → lowercase.

---

### 4. Template Location

**Directory**: `skills/system/zenix/_starter/`

**Command**: `zenix create <name>`

```
skills/system/zenix/
├── _starter/              # Template for new skills
│   ├── SKILL.md
│   ├── env
│   ├── run
│   └── scripts/
│       └── {{name}}.sh    # Default command
├── scripts/
│   ├── zenix-create.sh    # Uses _starter/
│   └── ...
└── ...
```

**Scope**: Minimal template (system-level only)
- No dependencies on core skills
- No `lib/`, `config/`, `hooks/`, `agents/` folders
- Add when needed

---

### 5. Lazy Hook Rebuild

**Trigger**: Zenix dispatcher checks on every invocation

**How it works**:
1. Every time you run any `zenix` command
2. Quick timestamp check: has any `hooks/settings.yaml` been modified since `settings.json`?
3. If yes → rebuild automatically
4. If no → proceed immediately (no delay)

**Implementation** (in zenix dispatcher):
```zsh
# Check if any hook config is newer than settings.json
_settings="$ZENIX_ROOT/.claude/settings.json"
if [[ -f "$_settings" ]]; then
    for _yaml in "$ZENIX_ROOT"/skills/*/*/hooks/settings.yaml(N); do
        [[ -f "$_yaml" ]] || continue
        if [[ "$_yaml" -nt "$_settings" ]]; then
            zenix hook build >/dev/null 2>&1
            break
        fi
    done
fi
```

**Why not SessionStart hook?**
- User primarily uses `agent` command directly, not Claude CLI
- Zenix dispatcher is the actual entry point
- Lazy check is fast (just file metadata) and always current

---

### 6. Directory Structure

**Minimal skill** (info-only):
```
skills/category/name/
└── SKILL.md             # Just documentation
```

**Simple skill** (single command):
```
skills/category/name/
├── SKILL.md
├── env                  # Can use $SKILL_DIR
└── scripts/
    └── name.sh          # Default command
```

**Standard skill**:
```
skills/category/name/
├── SKILL.md             # Documentation (CAPS)
├── env                  # Environment setup
├── run                  # Optional: custom routing (Node.js, Python)
├── scripts/             # Commands
│   ├── name.sh          # Default command
│   ├── name-list.sh     # zenix name list
│   ├── name-create.sh   # zenix name create
│   └── helper.sh        # Internal (no prefix)
├── lib/                 # Shared functions
├── config/              # Configuration files
├── hooks/               # Lifecycle hooks
│   ├── settings.yaml
│   └── *.sh
├── agents/              # Agent definitions
├── templates/           # Output templates
├── watchers/            # Auto-discovered triggers
├── _starter/            # Template for sub-creation (optional)
└── data -> ~/.zenix/data/name/  # Symlink to persistent storage
```

---

## Convention Summary

| Convention | Rule |
|------------|------|
| **SKILL_DIR** | Auto-set in root env before sourcing skill's env |
| **Cross-skill** | `$MEMORY_DIR`, `$BROWSER_DIR`, etc. auto-exported |
| **Commands** | `scripts/<skill>-<cmd>.sh` → `zenix <skill> <cmd>` |
| **Default command** | `scripts/<skill>.sh` → `zenix <skill>` |
| **Internal scripts** | No `<skill>-` prefix → not exposed |
| **Meta files** | CAPS (SKILL.md, README.md) |
| **Config files** | lowercase (settings.yaml) |
| **Template** | `_starter/` directory |
| **Hook rebuild** | Lazy check in dispatcher |

---

## Implementation Plan

### Phase 1: Dynamic SKILL_DIR

1. Update `~/.zenix/env` to set SKILL_DIR and NAME_DIR in the loop
2. Test with existing skills (non-breaking)

### Phase 2: Lazy Hook Rebuild

1. Add timestamp check to zenix dispatcher
2. Remove manual `zenix hook build` from workflows

### Phase 3: Command Auto-Discovery

1. Implement `<skill>-<cmd>.sh` detection in dispatcher
2. Update `show_help` to auto-generate from detected commands
3. Migrate one skill as proof-of-concept

### Phase 4: Template Migration

1. Move `templates/starter/` → `_starter/`
2. Update `zenix create` to use new location
3. Simplify template (minimal, system-only)

### Phase 5: Migrate Existing Skills

1. Rename scripts to `<skill>-<cmd>.sh` pattern
2. Remove SKILL_DIR boilerplate from run files
3. Remove case statements (use auto-routing)

---

## Success Criteria

- [ ] `zenix create foo` produces working skill with zero manual edits
- [ ] Skills have no `SKILL_DIR` boilerplate (auto-provided)
- [ ] Adding a command = adding `<skill>-<cmd>.sh` file
- [ ] Hooks auto-rebuild when config changes
- [ ] Existing skills continue to work during migration

---

## Open Questions (Resolved)

| Question | Decision |
|----------|----------|
| SKILL_DIR injection method | Dynamic in root env (not dispatcher runtime) |
| Command detection pattern | `<skill>-<cmd>.sh` (not underscore prefix) |
| Manifest format | Keep SKILL.md as-is (no skill.yaml) |
| Template location | `_starter/` with `zenix create` |
| Hook rebuild trigger | Zenix dispatcher (not SessionStart) |
| Template scope | System only (no core deps) |
