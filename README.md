# agent-skills

My personal [agent skills](https://opencode.ai/docs/skills/). Each skill lives in `skills/<name>/SKILL.md` and is picked up by any agent that reads `~/.agents/skills` (OpenCode, and others via the skills CLI).

## Skills

The `feature-*` skills form a pipeline: plan a feature locally, build it on a remote worker, review the result, then open a PR.

```
feature-plan → feature-dispatch → feature-review → feature-pr
```

After `feature-dispatch` starts the worker it waits for it, and `feature-review` begins automatically when the worker reports `DONE`. `feature-pr` removes the worktrees, branches and workflow files for the feature once the PR is open.

| Skill | What it does |
| --- | --- |
| [`feature-plan`](skills/feature-plan/SKILL.md) | Plans a feature with you and writes a self-contained plan file a remote agent can build without further questions. |
| [`feature-dispatch`](skills/feature-dispatch/SKILL.md) | Hands the plan to a worker agent on a remote host via `rex`. The worker builds it in a git worktree, pushes a `feature/<slug>` branch and reports status. |
| [`feature-review`](skills/feature-review/SKILL.md) | Fetches the pushed branch into a local worktree, checks it against the plan, runs verification, opens a diff tab in `rex` and reports findings. |
| [`feature-pr`](skills/feature-pr/SKILL.md) | After you've reviewed the branch, opens a GitHub PR with `gh` (title and body built from the plan, worker status and review) and then removes the feature's worktrees, local branches, tabs and workflow files. It never merges. |

### Requirements

The `feature-*` skills assume:

- `rex` and a configured remote host (the default is named `Home Server`; change `HOST` in `feature-dispatch`)
- `git`, `opencode` and push access to the repo's origin on that host
- [`gh`](https://cli.github.com/) authenticated locally, for `feature-pr`

## Install

### Local development (recommended)

Clone the repo and symlink every skill into `~/.agents/skills`, so edits go live immediately:

```sh
git clone https://github.com/alexknipfer/agent-skills.git
cd agent-skills
./install.sh
```

`install.sh` is safe to re-run. It reports each skill as `linked` or `ok` (already linked), and skips anything in `~/.agents/skills` that's a real directory instead of a symlink, so it never overwrites other skills. Set `AGENT_SKILLS_DIR` to link somewhere other than `~/.agents/skills`.

### Skills CLI

To copy the skills instead of symlinking them:

```sh
npx skills add alexknipfer/agent-skills
```

## Adding a skill

1. Create `skills/<name>/SKILL.md` with `name` and `description` frontmatter. The description is what the agent uses to decide when to load the skill, so say when to use it.
2. Run `./install.sh` to link it.
3. Commit and push.

Third-party skills (for example `find-skills` and `rex`) are installed with the skills CLI and are intentionally not kept in this repo.
