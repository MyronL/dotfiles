---
description: Monitor a PR until green — handle Copilot comments and pipeline failures
argument-hint: "[pr-number]  (defaults to the current branch's PR)"
---

Monitor a pull request through to merge-ready. Keep going on your own until the
pipeline is green and all Copilot comments are handled — don't stop to ask
unless you hit something only I can decide.

## 1. Identify the PR

PR number: **$1**

If `$1` is empty, resolve it from the current branch:
`gh pr view --json number,title,headRefName -q '.number'`

The repo is the one you are in. `gh` fills in `{owner}` and `{repo}` below from
the current checkout, so leave them as written.

If the repo has a `.claude/do-ticket-profile.md`, read its known flakes, hook
quirks, and format/lint lines before you start.

## 2. Watch the pipeline — checking Copilot between stints

Copilot usually posts its review within a few minutes of a push — long before
a slow test suite finishes. Handle its comments as soon as they appear instead of waiting for
the pipeline.

Watch in **bounded stints**: run `gh pr checks <pr> --watch --interval 60` with
a Bash tool timeout of ~180000 ms (3 min). The command being killed by the
timeout is expected, not an error. After each stint:

1. Check for new unresolved Copilot threads (the GraphQL query in step 4). Any
   found → handle them now (step 4), then come back here.
2. Checks still pending and no new comments → start another watch stint.

(Foreground `sleep` is blocked in this environment — bounded `--watch` stints
are the right way to wait; never sleep between polls.)

When the watch returns on its own (all checks complete), evaluate every check:

- **All green** → do a final Copilot sweep (step 4), then report merge-ready.
- **Something failed** → go to step 3.

## 3. Triage a failed check

For each failed check, find the run and inspect what broke:
`gh run view <run-id> --log-failed` (get `<run-id>` from `gh pr checks <pr>` or
`gh run list --branch <branch>`).

Decide the cause before touching anything:

- **Our diff caused it** (a test we changed/added, a compile/type/lint error
  from our code) → fix it on the branch, commit, push, then go back to step 2.
- **Flake / infra / hang — NOT our diff** → cancel if still hanging and rerun the
  failed jobs: `gh run rerun <run-id> --failed`. Then go back to step 2.

Flake signals (rerun, don't "fix"):
- Anything the repo profile lists as a known flake or that matches its flake
  signature.
- Timeouts, runner hangs, setup failures, or connection blips to an external
  service.

Rule of thumb: if the failing test is one we did **not** touch and it smells
like the above, it's a flake → rerun. If it's a test tied to our change,
inspect and fix.

Loop steps 2–3 until the pipeline is fully green.

## 4. Handle Copilot review comments

Run this whenever new Copilot comments appear (between watch stints in step 2)
and as a final sweep once the pipeline is green — don't wait for checks to
finish before addressing comments.

Fetch them:
- `gh pr view <pr> --json reviews`
- `gh api 'repos/{owner}/{repo}/pulls/<pr>/comments'`

For each Copilot comment, decide:
- **Worth addressing** → make the fix on the branch (commit + push; this restarts
  the pipeline, so return to step 2 afterward).
- **Not applicable / already fine** → don't write code.

Either way, once a comment is addressed or you've decided it's not applicable,
**resolve its thread** (don't just reply). Resolving means marking the GitHub
review thread resolved via GraphQL, not pushing a code fix:

```bash
# list unresolved threads + their node IDs
gh api graphql -f query='
query($owner:String!,$repo:String!,$pr:Int!){
  repository(owner:$owner,name:$repo){
    pullRequest(number:$pr){
      reviewThreads(first:100){
        nodes{ id isResolved comments(first:1){ nodes{ author{login} body } } }
      }
    }
  }
}' -F owner='{owner}' -F repo='{repo}' -F pr=<pr>

# resolve one
gh api graphql -f query='
mutation($id:ID!){ resolveReviewThread(input:{threadId:$id}){ thread{ isResolved } } }' \
  -F id=<thread-node-id>
```

## 5. Report

When the pipeline is green and every Copilot thread is resolved, give a short
status: pipeline green, what (if anything) you fixed vs. reran, which Copilot
comments you addressed vs. resolved-as-not-applicable, and that it's merge-ready.
Then write a `result:` line so the run is marked complete.
