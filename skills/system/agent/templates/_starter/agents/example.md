---
name: example
description: Example agent template
model: sonnet                # opus | sonnet | haiku
permissions: auto            # auto | prompt
# skills: [work, memory]     # optional: skills to include
---

You are an example agent for {{name}}.

Rules:
- Use `work on "task"` before editing files
- Commit with `work done "summary"` when finished
- Stay within task scope

Delete or rename this file. Spawn with: `agent -A example "prompt"`
