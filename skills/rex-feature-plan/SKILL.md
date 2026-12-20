---
name: rex-feature-plan
description: Plan a feature with the user and write a self-contained plan file that a remote worker agent can build without further questions. Use when the user wants to plan a feature before handing it to a worker (rex-orchestrator, then rex-feature-dispatch).
---

# Rex feature plan

Produce a plan that an agent on another machine can execute with no access to this conversation.

## Workflow

1. Explore the repo first (AGENTS.md, structure, related code). Ask the user only what the code can't answer.
2. Agree on scope with the user. Split into several plans if the work has independent parts. Each plan becomes one worker, one worktree and one branch, so plans must not edit the same files.
3. Pick a short kebab-case `slug` per plan, for example `add-playlist-tool`.
4. Write the plan to `~/.feature-workflow/<repo>/<slug>/plan.md`. `<repo>` is the basename of the git root. Create the directory if needed. Don't write it inside the repo.
5. Show the user the plan path and summary, and stop. Dispatch only when they ask. Use the `rex-orchestrator` skill, which picks the host and then calls `rex-feature-dispatch`.

## Plan format

```markdown
# <Feature title>

- Repo: <repo>
- Origin: <git remote get-url origin>
- Base branch: <usually main>
- Host: <optional host id from ~/.feature-workflow/hosts.json>
- Kind: <optional tag that selects a host, for example gpu>
- Slug: <slug>
- Branch: feature/<slug>

## Goal
What and why, in a few sentences.

## Requirements
Concrete, testable bullet points.

## Approach
Files to create or change, patterns to follow (cite existing files), and decisions already made.

## Out of scope
What the worker must not touch.

## Verification
Exact commands that must pass before finishing (typecheck, lint, tests, evals). Ignored `.env*` files are copied into the worktree, so list evals and anything else that needs credentials.
```

Leave `Host` and `Kind` out unless the user names one or the work clearly needs a particular kind of host. The orchestrator asks when it can't decide.

Write every path relative to the repo root. Include the decisions made in conversation. The worker can't ask you about them.
