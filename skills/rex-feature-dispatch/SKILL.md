---
name: rex-feature-dispatch
description: Hand a feature plan to a worker agent on a remote Rex host. The worker builds it in a git worktree, pushes a branch and reports status. Normally started by rex-orchestrator, which picks the host. Use after rex-feature-plan, when the user says to dispatch, send to the worker, or build on the server.
---

# Rex feature dispatch

Runs a worker for a plan from `rex-feature-plan` on a Rex host. The host is chosen by `rex-orchestrator` and recorded in `$wf/dispatch.json`. If that file doesn't exist yet, run the orchestrator's host selection first. Don't default to a host. Load the `rex` skill first if you haven't. Its rules apply, including to `-S`: pass the host's full label before the command and set paths for the host, not this machine.

```sh
repo=<basename of git root>      # for example spotify-agent
slug=<plan slug>
base=main                        # from the plan
wf="$HOME/.feature-workflow/$repo/$slug"   # same layout locally and on the host
HOST=$(jq -r .host "$wf/dispatch.json")    # label chosen by rex-orchestrator
```

## 0. Preconditions

Check these once per host and tell the user what is missing. Don't install or authenticate anything without asking.

```sh
rex hosts check --json
rex -S "$HOST" run --wait --json -- bash -ic 'command -v git opencode node; git ls-remote origin >/dev/null 2>&1 && echo git-ok'
```

Then capture the pane and read it. The worker needs `git` and `opencode` on the host, push access to the repo's origin (SSH key or `gh auth login`) and provider credentials for opencode. Use `bash -ic` for anything that needs node or pnpm, because mise sets them up in the interactive shell.

## 1. Prepare the repo and worktree on the host

The host keeps a clone at `~/Projects/<repo>` and worktrees at `~/Projects/.worktrees/<repo>/<slug>`.

```sh
origin=$(git remote get-url origin)
rex -S "$HOST" run --wait --focus=false --json -- bash -lc "
  set -e
  [ -d ~/Projects/$repo/.git ] || git clone '$origin' ~/Projects/$repo
  cd ~/Projects/$repo
  git fetch origin
  mkdir -p ~/Projects/.worktrees/$repo ~/.feature-workflow/$repo/$slug
  git worktree add ~/Projects/.worktrees/$repo/$slug -b feature/$slug origin/$base
  # git worktrees don't copy ignored files such as .env.local; the worker needs them for evals and tests
  for f in ~/Projects/$repo/.env*; do [ -f \"\$f\" ] && cp \"\$f\" ~/Projects/.worktrees/$repo/$slug/; done; true
"
rex cp "$wf/plan.md" "$HOST:.feature-workflow/$repo/$slug/plan.md"
```

If the branch or worktree already exists on the host, or the branch exists on origin (`git ls-remote --heads origin feature/$slug`), stop and ask. Don't reuse or delete it.

## 2. Start the worker

Use one host session per repo and one tab per worker.

```sh
rex -S "$HOST" ls --json     # reuse the session named $repo if it exists
rex -S "$HOST" new "$repo" --json
```

Run opencode in the worktree. `opencode run` is non-interactive and exits when the agent finishes. `--auto` approves permissions that aren't explicitly denied, which is safe only because the worktree is isolated.

Pass the user's git identity so the worker's commits aren't authored by a placeholder (hosts often have no git identity). These values aren't secrets.

```sh
rex -S "$HOST" window new "$slug" -s "$remote_session" --keep-open --focus=false --json \
  --env GIT_AUTHOR_NAME="$(git config user.name)" --env GIT_AUTHOR_EMAIL="$(git config user.email)" \
  --env GIT_COMMITTER_NAME="$(git config user.name)" --env GIT_COMMITTER_EMAIL="$(git config user.email)" -- \
  bash -ic "cd ~/Projects/.worktrees/$repo/$slug && exec opencode run --auto --title 'worker: $slug' \
  -f ~/.feature-workflow/$repo/$slug/plan.md \
  'You are a worker agent. Implement the attached plan completely in this worktree. Follow the worker contract in the plan directory: ~/.feature-workflow/$repo/$slug/CONTRACT.md'"
```

Save `.block_ids[0]` as `worker_block`. Add it to `$wf/dispatch.json` locally, keeping the `host_id` and `host` the orchestrator wrote, so a later session can find it:

```sh
jq --arg s "$remote_session" --arg b "$worker_block" --arg br "feature/$slug" --arg t "$(date -u +%FT%TZ)" \
  '. + {session:$s, block:$b, branch:$br, started:$t, state:"dispatched"}' "$wf/dispatch.json" > "$wf/dispatch.json.tmp" \
  && mv "$wf/dispatch.json.tmp" "$wf/dispatch.json"
```

Before starting, write the worker contract to the host (`~/.feature-workflow/$repo/$slug/CONTRACT.md`) with:

```markdown
# Worker contract
1. Work only in this worktree, on branch feature/<slug>. Don't touch other worktrees or the main clone.
2. Read AGENTS.md and the plan. Install dependencies if needed.
3. Make small, meaningful commits with clear messages.
4. Run every command in the plan's Verification section. Fix failures.
5. Push: `git push -u origin feature/<slug>`. Then confirm it landed: `git ls-remote --heads origin feature/<slug>` must print your commit. If it doesn't, the push failed: fix it or write `FAILED`.
6. Write `status` in this directory. First line is `DONE`, `BLOCKED` or `FAILED`. Then a summary of what changed, the verification results, and any open questions or deviations from the plan. Write `DONE` only after the push is confirmed.
7. Ignored files such as `.env.local` were copied into the worktree so verification can run. Never commit them. Run every Verification command, including evals. Don't report one as skipped for missing credentials without first checking the worktree's `.env*` files.
8. Don't ask questions. If the plan is ambiguous, pick the simplest reading and note it in `status`. If you can't continue, write `BLOCKED` with the reason.
Never merge, force-push or push to the base branch.
```

## 3. Wait, then review automatically

Don't poll in a loop, and don't wait for the user to ask. The worker's tab ends when `opencode run` exits, and `rex wait` returns then. Right after starting the worker, tell the user it is running, then block on it in the background so you are notified when it finishes:

```sh
rex -S "$HOST" wait "$worker_block" --json      # run with the shell tool's background option
```

If the harness can't run background commands, run `rex -S "$HOST" wait "$worker_block" --for 10m --json` repeatedly instead, checking nothing else between runs. A timeout doesn't mean the worker failed.

When the wait returns, read the result:

```sh
rex -S "$HOST" run --wait --json -- cat ~/.feature-workflow/$repo/$slug/status
rex -S "$HOST" capture -b "$worker_block" --trim | tail -n 40   # if the status file is missing
```

Record the outcome in `dispatch.json` by setting `state` to `done`, `blocked` or `failed` (a missing status file counts as `failed`), using the same `jq` pattern as above.

- `DONE`: tell the user in one line, then **start the `rex-feature-review` skill immediately**. Don't ask first.
- `BLOCKED`, `FAILED`, or no status file: report the reason and the host, and stop. Don't review.

The user can watch live by opening the host session in the Rex app. `rex -C <client> do session.select session_id=...` works if Remote Control is on.
