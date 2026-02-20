---
name: agent
description: Agent launcher with modes and session management.
---

# Agent

Launches agent sessions with mode-based configuration from `provider.yaml`.

## Usage

```bash
agent "prompt"                          # New session (default mode)
agent --mode once "quick question"      # Mode preset from provider.yaml
agent --model sonnet "task"             # Specific model

agent resume <cc-shortid> "prompt"      # Resume session via claude
agent resume <cc-shortid> --yaml "q"    # Resume via YAML + direct API

agent skill                             # List agent templates
agent skill researcher "task"           # Run with template

agent list                              # fzf session picker
```

## Architecture

```
agent "prompt"
 │
 ├── agent.sh (core)
 │    ├── reads config/provider.yaml
 │    ├── --mode → flag string
 │    ├── creates workspace: ~/.workspace/cc-<shortid>
 │    ├── exports WORKSPACE, PROJECT
 │    ├── wraps with zmx
 │    └── exec claude <flags> "prompt"
 │
 ├── agent-resume.sh
 │    ├── find_session: cc-shortid → full UUID + project dir
 │    ├── default: delegates to agent.sh --resume
 │    └── --yaml: python3 yaml-api.py (direct API)
 │
 ├── agent-skill.sh
 │    ├── no args: list templates
 │    └── with name: read .md → --mode + --system-prompt → agent.sh
 │
 └── agent-list.sh
      └── zmx list + fd YAML → fzf → agent-resume
```

## Configuration

### config/provider.yaml

```yaml
models:
  opus:
    model: claude-opus-4-5
    endpoint: https://api.anthropic.com/v1/messages

frameworks:
  claude-code:
    command: claude
    workspace_prefix: cc
    default_model: opus
    default_mode: bypass
    modes:
      bypass: --permission-mode bypassPermissions
      auto: --allow-dangerously-skip-permissions --permission-mode acceptEdits
      once: --model claude-haiku-4-5-20251001 --permission-mode bypassPermissions
      readonly: --tools Read,Glob,Grep,WebFetch,WebSearch,Task
```

### agents/*.md (Templates)

```markdown
---
mode: readonly
skills: all
---

You are a senior code reviewer...
```

## Environment

agent.sh exports these before launching claude:

```bash
SESSION_ID=27cdae04-eae0-4f66-8f9f-de84de1427d7   # full UUID
DISPLAY_ID=cc-27cdae04                              # prefix + first 8 chars
WORKSPACE=~/.workspace/cc-27cdae04
PROJECT=/path/to/project
```

## Workspace

Format: `~/.workspace/<prefix>-<shortid>` (prefix from `workspace_prefix` in provider.yaml, e.g. `cc` for claude-code).

Workspace is pre-created by agent.sh and granted via `--add-dir`.

## Session Lookup

`find_session` resolves partial IDs by searching:

1. Workspace JSONL dirs (`~/.claude/projects/*--workspace-*`)
2. YAML memory (`~/.zenix/data/memory/sessions/`)
3. Non-workspace JSONL (raw claude sessions)

Returns: `display_id\tfull_id\tframework\tproject_dir`
