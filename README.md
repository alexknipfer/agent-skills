# agent-skills

My personal [agent skills](https://opencode.ai/docs/skills/). Each skill lives in `skills/<name>/SKILL.md` and is picked up by any agent that reads `~/.agents/skills` (OpenCode, and others via the skills CLI).

## Skills

The `rex-*` skills form a pipeline: plan a feature locally, build it on a remote worker, review the result, then open a PR. `rex-orchestrator` sits above them and decides which host runs each feature.

```
rex-feature-plan → rex-orchestrator → rex-feature-dispatch → rex-feature-review → rex-feature-pr
```

The orchestrator picks a host from `~/.feature-workflow/hosts.json` and records it in the feature's `dispatch.json`. After `rex-feature-dispatch` starts the worker it waits for it, and `rex-feature-review` begins automatically when the worker reports `DONE`. `rex-feature-pr` removes the worktrees, branches and workflow files for the feature once the PR is open.

| Skill | What it does |
| --- | --- |
| [`rex-orchestrator`](skills/rex-orchestrator/SKILL.md) | Chooses the host for a plan (from the plan's `Host`/`Kind` or by asking you), records it and the feature's state in `dispatch.json`, and lists or resumes in-flight features. It doesn't plan, build, review or open PRs. |
| [`rex-feature-plan`](skills/rex-feature-plan/SKILL.md) | Plans a feature with you and writes a self-contained plan file a remote agent can build without further questions. |
| [`rex-feature-dispatch`](skills/rex-feature-dispatch/SKILL.md) | Hands the plan to a worker agent on the chosen host via `rex`. The worker builds it in a git worktree, pushes a `feature/<slug>` branch and reports status. |
| [`rex-feature-review`](skills/rex-feature-review/SKILL.md) | Fetches the pushed branch into a local worktree, checks it against the plan, runs verification, opens a diff tab in `rex` and reports findings. |
| [`rex-feature-pr`](skills/rex-feature-pr/SKILL.md) | After you've reviewed the branch, opens a GitHub PR with `gh` (title and body built from the plan, worker status and review) and then removes the feature's worktrees, local branches, tabs and workflow files. It never merges. |

### Requirements

The `rex-*` skills assume:

- `rex` and at least one configured remote host
- `~/.feature-workflow/hosts.json` listing your hosts (not committed to this repo):

  ```json
  {
    "default": "home-server",
    "hosts": [
      { "id": "home-server", "label": "Home Server", "tags": ["linux", "general"], "notes": "Default worker box." }
    ]
  }
  ```

  `label` is the exact Rex host label. `tags` are free-form and match a plan's `Kind:`.
- `git`, `opencode` and push access to the repo's origin on each host
- `jq`, and [`gh`](https://cli.github.com/) authenticated locally for `rex-feature-pr`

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
