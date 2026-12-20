---
name: rex-orchestrator
description: Choose which Rex host runs a planned feature and track every in-flight feature. Use before rex-feature-dispatch when the user says to dispatch or build a plan, when they ask what features are running or where, or when they want to resume work after losing the session. Owns the host registry; does not plan, build, review or open PRs.
---

# Rex orchestrator

Routes a plan from `rex-feature-plan` to a host and keeps track of where each feature lives. It makes no code changes. Planning, building, review and PRs stay in their own skills. Load the `rex` skill first if you haven't.

```sh
wfroot="$HOME/.feature-workflow"
hosts="$wfroot/hosts.json"
repo=<basename of git root>
slug=<plan slug>
wf="$wfroot/$repo/$slug"
```

## 1. Load the host registry

Read `$hosts`:

```json
{
  "default": "home-server",
  "hosts": [
    {
      "id": "home-server",
      "label": "Home Server",
      "tags": ["linux", "general"],
      "notes": "Default worker box. Has git, opencode, mise."
    }
  ]
}
```

- `label` is the exact Rex host label passed to `rex -S`.
- `tags` are free-form (`gpu`, `macos`, `work-vpn`). `notes` say what the host is good for.

If the file is missing, tell the user and offer to create it with one entry for the host they name (id, exact Rex label, tags). Don't guess a label. Confirm labels with `rex hosts check --json`.

## 2. Choose a host

Read the plan's `Host:` and `Kind:` lines (`$wf/plan.md`), in this order:

1. `Host:` names an id in the registry: use it.
2. `Kind:` matches the `tags` of exactly one host: use it.
3. Neither is set and only one host exists, or `default` is set: propose that host.
4. Anything else (no match, several matches, unknown id): list the candidates with their `notes` and ask the user.

Say which host you picked and why in one line. Ask for confirmation only when step 4 applied or when you proposed a host in step 3 with several hosts registered. If the chosen host fails `rex hosts check`, report it and ask. Never fall back to another host silently.

## 3. Hand off to dispatch

Record the choice before any work starts, so a crash mid-setup can still be resumed and cleaned up:

```sh
mkdir -p "$wf"
jq -n --arg id "$host_id" --arg h "$host_label" --arg r "$repo" --arg s "$slug" \
  '{host_id:$id, host:$h, repo:$r, slug:$s, state:"preparing"}' > "$wf/dispatch.json"
```

Then run `rex-feature-dispatch`. It reads `.host` from this file and adds the session, block, branch and start time. Every skill updates `state` as the feature moves:

`preparing` → `dispatched` → `done` | `blocked` | `failed` → `in-review` → `pr-open`

The file is deleted with the rest of `$wf` when `rex-feature-pr` cleans up.

## 4. Status and resume

When asked what is running, or when starting a session with unfinished work, scan `$wfroot/*/*/dispatch.json` and print a table: repo, slug, host, state, started.

For each `dispatched` entry, check the worker without blocking:

```sh
rex -S "<host>" wait "<block>" --for 1s --json
```

A timeout means it is still running. If the block is gone, read `~/.feature-workflow/<repo>/<slug>/status` on the host. Then offer the next step:

- `done`: start `rex-feature-review`.
- `blocked` or `failed`: show the reason and ask.
- `dispatched` and still running: offer to wait on it in the background (see `rex-feature-dispatch` step 3).
- `preparing`: the setup was interrupted. Check the host for an existing worktree or branch and ask before reusing or removing anything.
- `in-review` or `pr-open`: tell the user where it stands and offer the next skill.

## Rules

- Don't dispatch unless the user asks. Don't skip the PR title and body approval. Never merge.
- One host session per repo and one tab per worker, as `rex-feature-dispatch` defines.
- Only add to `hosts.json` when the user asks. Don't edit or delete other entries.
