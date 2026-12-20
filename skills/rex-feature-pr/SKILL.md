---
name: rex-feature-pr
description: Open a GitHub pull request for a feature branch after the user has finished reviewing it (rex-feature-review). It builds the title and body from the plan, worker status and review, creates the PR with gh, then cleans up. Use when the user approves a reviewed feature and asks to create or open a PR.
---

# Rex feature PR

Final step of plan → dispatch → review. Open a PR for `feature/<slug>`, which the worker already pushed. Don't merge.

```sh
repo=<basename of git root>
slug=<plan slug>
wf="$HOME/.feature-workflow/$repo/$slug"
HOST=$(jq -r .host "$wf/dispatch.json")   # read now: cleanup deletes $wf
```

## 1. Check it's ready

- The user has completed review and wants a PR. If review isn't done, offer `rex-feature-review` first.
- If review requested changes that haven't been addressed, stop.
- The worker's `status` is `DONE`. Copy it with `rex cp "$HOST:.feature-workflow/$repo/$slug/status" "$wf/status"` if it isn't local.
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

Save the body to `$wf/pr-body.md`. Run `gh` on this machine. If `gh` is missing or `gh auth status` fails, tell the user and stop. After it succeeds, set `state` to `pr-open` in `$wf/dispatch.json`.

```sh
gh pr create --head feature/$slug --base <base> --title "<title>" --body-file "$wf/pr-body.md" --draft
```

Open it for the user with `rex open <url>` if they want to see it. Keep the URL for your final report.

## 4. Clean up

Once the PR is created, clean up everything for this feature without asking. The PR needs the remote branch, so never delete that.

```sh
# local review worktree and its copied .env files
git worktree remove --force ../.worktrees/$repo/$slug
# host worktree, local branch and workflow files
rex -S "$HOST" run --wait --json -- bash -lc "cd ~/Projects/$repo && git worktree remove --force ~/Projects/.worktrees/$repo/$slug; git branch -D feature/$slug; rm -rf ~/.feature-workflow/$repo/$slug"
# local workflow files (plan, status, review, PR body, URL)
rm -rf "$wf"
```

Then:
- Close the review tab and any worker tab (`rex window close`). Kill the host session with `rex kill` only if no other worker runs in it.
- Remove now-empty `.worktrees/$repo`, `.worktrees`, and `.feature-workflow/$repo` directories (`rmdir`, ignoring errors).
- Run `git worktree prune` locally and on the host, then list worktrees on both to confirm.

Report the PR URL last, since `$wf/pr-url` is deleted. If creating the PR failed, don't clean up.
