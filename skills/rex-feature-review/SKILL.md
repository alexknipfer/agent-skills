---
name: rex-feature-review
description: Review a feature branch that a remote worker pushed. Runs automatically when the worker finishes with DONE. It fetches the branch into a local worktree, checks it against the plan, runs verification, opens a diff tab in rex and reports findings. Use when a worker is DONE or the user asks to review a feature branch.
---

# Rex feature review

Reviews work from `rex-feature-dispatch` on this machine. It starts automatically when the worker finishes with `DONE`; the user shouldn't have to ask. Load the `rex` skill if you need to open tabs or read worker panes.

```sh
repo=<basename of git root>
slug=<plan slug>
wf="$HOME/.feature-workflow/$repo/$slug"
HOST=$(jq -r .host "$wf/dispatch.json")   # host the feature was dispatched to
```

Set `state` to `in-review` in `$wf/dispatch.json` when you start.

## 1. Check the worker's status

```sh
rex -S "$HOST" run --wait --json -- cat ~/.feature-workflow/$repo/$slug/status
```

Read the result from the pane with `rex -S "$HOST" capture`. If it isn't `DONE`, tell the user and stop unless they want a partial review. Copy the status file locally with `rex cp "$HOST:.feature-workflow/$repo/$slug/status" "$wf/status"`.

The status file is the worker's claim, not proof. Confirm the branch is really on origin: `git ls-remote --exit-code --heads origin feature/$slug`. If it isn't, tell the user the push failed or the branch was deleted, and ask before pushing it from the host.

## 2. Fetch the branch into a local worktree

Never switch the user's current checkout.

```sh
git fetch origin feature/$slug
git worktree add ../.worktrees/$repo/$slug origin/feature/$slug   # relative to the repo root
```

If the worktree already exists, run `git -C <path> pull --ff-only` instead.

## 3. Review

1. Read `$wf/plan.md` and the status file.
2. Get the diff: `git diff origin/<base>...origin/feature/$slug`, and `--stat` for scope.
3. Check each requirement in the plan. Check scope: flag changes in the plan's "Out of scope" area and unrelated edits.
4. Run the plan's Verification commands in the review worktree (`pnpm install` first if needed). Report real results. Worktrees don't copy ignored files, so first copy the repo's `.env*` files from the main checkout into the review worktree (`cp <repo root>/.env* <review worktree>/ 2>/dev/null`). Run evals and anything else that needs credentials. Don't report a command as skipped for missing credentials until you've checked those files.
5. Review for bugs, missing tests, style that contradicts AGENTS.md, and leftover debug code or secrets.

Open the diff for the user in Rex:

```sh
rex window new "Review: $slug" -c <review worktree> --keep-open --focus=false --json -- git --no-pager diff origin/<base>...HEAD
```

## 4. Report

Give a verdict (approve, request changes or reject) with findings ordered by severity and file references. Don't edit the code yourself and don't merge.

- **Request changes:** write the findings to `$wf/review.md` and offer to send them to the worker. To do that, copy the file to the host and start a follow-up worker with `opencode run --continue` in the same worktree. The `rex-feature-dispatch` skill describes the setup.
- **Approve:** continue to the `rex-feature-pr` skill to draft the PR and ask the user to approve the title and body. Don't merge.
