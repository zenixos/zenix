---
name: agent
description: Agent launcher with modes and session management.
---

# Agent

Launches agent sessions with mode-based configuration from `provider.yaml`.

## Usage

```nu
agent "prompt"                          # New session (default mode)
agent --mode once "quick question"      # Mode preset from provider.yaml
agent --model haiku "task"              # Specific model

agent resume <cc-shortid> "prompt"      # Resume session via claude
agent resume <cc-shortid> --yaml "q"    # Resume via YAML + direct API

agent template                          # List agent templates
agent template <name> "prompt"          # Run with template

agent list                              # fzf session picker
```

## Architecture

```
agent "prompt"
 │
 ├── agent.nu (core)
 │    ├── open config/provider.yaml
 │    ├── --mode → flag string from frameworks.<fw>.modes
 │    ├── --model → model ID from models.<alias>.id
 │    ├── creates workspace: ~/.workspace/<prefix>-<shortid>
 │    ├── exports session context as system prompt
 │    └── exec claude <flags> "prompt" (via zmx if tmux enabled)
 │
 ├── agent-resume.nu
 │    ├── fast path: zmx reattach if running
 │    ├── session-lookup: TSV index + fallback dir scan
 │    ├── default: delegates to agent.nu --resume
 │    └── --yaml: python3 yaml-api.py (direct API)
 │
 ├── agent-template.nu
 │    ├── no args: list templates (glob agents/*.md)
 │    └── with name: parse frontmatter → mode/model/framework/skills → agent.nu
 │
 └── agent-list.nu
      └── zmx list + YAML memory → fzf → agent-resume
```

## Configuration

### config/provider.yaml (three-layer)

```yaml
providers:
  anthropic:
    endpoint: https://api.anthropic.com/v1/messages
    key_env: ANTHROPIC_API_KEY

models:
  opus:   { provider: anthropic, id: claude-opus-4-5 }
  sonnet: { provider: anthropic, id: claude-sonnet-4-5-20250929 }
  haiku:  { provider: anthropic, id: claude-haiku-4-5-20251001 }

frameworks:
  default: claude-code
  claude-code:
    command: claude
    prefix: cc
    tmux: true
    defaults: { model: opus, mode: bypass }
    modes:
      bypass: --permission-mode bypassPermissions
```

### agents/*.md (Templates)

```markdown
---
mode: readonly
model: haiku
framework: claude-code
skills: [work, memory]
---

You are a senior code reviewer...
```

## Session

agent.nu sets these before launching:

| Variable | Example |
|----------|---------|
| SESSION_ID | 27cdae04-eae0-4f66-8f9f-de84de1427d7 |
| DISPLAY_ID | cc-27cdae04 |
| WORKSPACE | ~/.workspace/cc-27cdae04 |
| PROJECT | /path/to/project |

## Workspace

Format: `~/.workspace/<prefix>-<shortid>` (prefix from `workspace_prefix` in provider.yaml).

Workspace is pre-created by agent.nu and granted via `--add-dir`.
