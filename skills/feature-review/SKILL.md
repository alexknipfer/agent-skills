---
name: feature-review
description: Review a feature branch that a remote worker pushed. It fetches the branch into a local worktree, checks it against the plan, runs verification, opens a diff tab in rex and reports findings. Use when a worker is DONE or the user asks to review a feature branch.
---

# Feature review

Reviews work from `feature-dispatch` on this machine. Load the `rex` skill if you need to open tabs or read worker panes.

```sh
repo=<basename of git root>
slug=<plan slug>
wf="$HOME/.feature-workflow/$repo/$slug"
```

## 1. Check the worker's status

```sh
rex -S "Home Server" run --wait --json -- cat ~/.feature-workflow/$repo/$slug/status
```

Read the result from the pane with `rex -S "Home Server" capture`. If it isn't `DONE`, tell the user and stop unless they want a partial review. Copy the status file locally with `rex cp "Home Server:.feature-workflow/$repo/$slug/status" "$wf/status"`.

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
4. Run the plan's Verification commands in the review worktree (`pnpm install` first if needed). Report real results.
5. Review for bugs, missing tests, style that contradicts AGENTS.md, and leftover debug code or secrets.

Open the diff for the user in Rex:

```sh
rex window new "Review: $slug" -c <review worktree> --keep-open --focus=false --json -- git --no-pager diff origin/<base>...HEAD
```

## 4. Report

Give a verdict (approve, request changes or reject) with findings ordered by severity and file references. Don't edit the code yourself and don't merge.

- **Request changes:** write the findings to `$wf/review.md` and offer to send them to the worker. To do that, copy the file to the host and start a follow-up worker with `opencode run --continue` in the same worktree. The `feature-dispatch` skill describes the setup.
- **Approve:** offer the `feature-pr` skill to open the PR and clean up. Don't merge.
