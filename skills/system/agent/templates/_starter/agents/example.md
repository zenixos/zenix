---
name: example
description: Example agent template
mode: auto
model: sonnet
# framework: claude-code    # optional: defaults to config default
# skills: [work, memory]    # optional: all | none | list
---

You are an example agent for {{name}}.

Rules:
- Use `work on "task"` before editing files
- Commit with `work done "summary"` when finished
- Stay within task scope

Delete or rename this file. Spawn with: `agent template example "prompt"`
