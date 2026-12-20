---
name: feature-pr
description: Open a GitHub pull request for a feature branch after the user has finished reviewing it (feature-review). It builds the title and body from the plan, worker status and review, creates the PR with gh, then offers cleanup. Use when the user approves a reviewed feature and asks to create or open a PR.
---

# Feature PR

Final step of plan → dispatch → review. Open a PR for `feature/<slug>`, which the worker already pushed. Don't merge.

```sh
repo=<basename of git root>
slug=<plan slug>
wf="$HOME/.feature-workflow/$repo/$slug"
```

## 1. Check it's ready

- The user has completed review and wants a PR. If review isn't done, offer `feature-review` first.
- If review requested changes that haven't been addressed, stop.
- The worker's `status` is `DONE`. Copy it with `rex cp "Home Server:.feature-workflow/$repo/$slug/status" "$wf/status"` if it isn't local.
- The branch exists on origin: `git ls-remote --exit-code --heads origin feature/$slug`.
- No PR exists yet: `gh pr list --head feature/$slug --state all`. If one does, report its URL and stop.

## 2. Write the PR

Read `$wf/plan.md`, `$wf/status` and `$wf/review.md` (if it exists). Look at the commits: `git log --oneline origin/<base>..origin/feature/$slug`.

- **Title:** short, imperative, under 70 characters. Follow the repo's commit or PR convention if AGENTS.md or recent history shows one.
- **Body:**

```markdown
## Summary
What changed and why, taken from the plan's Goal.

## Changes
Key changes as bullets.

## Verification
Commands that were run and their results, from the worker status and the review.

## Notes
Deviations from the plan, review findings that were accepted, and open questions. Omit this section if there are none.
```

Write only what happened. Don't invent test results. Show the user the title and body and wait for approval before creating the PR. Create it as a **draft** unless they say otherwise.

## 3. Create it

Save the body to `$wf/pr-body.md`. Run `gh` on this machine. If `gh` is missing or `gh auth status` fails, tell the user and stop.

```sh
gh pr create --head feature/$slug --base <base> --title "<title>" --body-file "$wf/pr-body.md" --draft
```

Save the URL to `$wf/pr-url`. Open it for the user with `rex open <url>` if they want to see it. Report the URL.

## 4. Clean up

Ask before removing anything. The PR needs the remote branch, so never delete that.

- Local review worktree: `git worktree remove ../.worktrees/$repo/$slug`
- Host worktree: `rex -S "Home Server" run --wait --json -- bash -lc "cd ~/Projects/$repo && git worktree remove ~/Projects/.worktrees/$repo/$slug"`
- Close the worker tab with `rex window close`, or `rex kill` the host session if no other workers run in it.
- Keep `~/.feature-workflow/$repo/$slug/` until the PR is merged. It holds the plan and review.
