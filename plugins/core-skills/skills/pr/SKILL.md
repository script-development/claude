---
name: pr
description: >
  Open or refresh the pull request for the current branch. Writes a body a reviewer can act on:
  Summary, Decisions, How it was tested, Risk and revert, and before/after Screenshots of each
  changed screen when the branch changes frontend files. Posts feedback on the linked issue when
  the project has a tracker. Use when a branch is done and needs its PR, or an open PR's body must
  follow a new push: "open the PR", "make a PR", "submit for review", "push and PR".
---

# Pull request

Open the pull request for this branch, with a body that tells the reviewer what was decided and
how the change was proven.

**Done means:**

- the PR is open against the base branch, or its body is refreshed after a push;
- the body holds Summary, Decisions, How it was tested, and Risk and revert, plus Screenshots when
  the branch changes what the app shows;
- the issue has its feedback comment, when the branch is linked to an issue;
- the developer has the PR's URL.

No review runs before the PR opens. The review on the PR checks the finished work once. A
developer who wants one earlier asks for it.

This skill reads `issue_tracker_skill`, `issue_tracker_project_id` and `references.browser` from
`.claude/project-context.md`. This plugin's README says how that file works.

## Read the branch

Find the base branch:

```bash
gh pr view --json baseRefName --jq '.baseRefName' 2>/dev/null || git symbolic-ref refs/remotes/origin/HEAD --short 2>/dev/null | sed 's|origin/||'
```

Then `git fetch origin <base>`. Every diff and log below compares against `origin/<base>`, and
only the fetch keeps that ref current.

Before you read `git status`, run the Swap check in
[`pr-screenshots.md`](../../references/pr-screenshots.md). A screenshot run that stopped partway
can leave the base branch's frontend files in the working tree. They look like uncommitted changes,
and a commit of them would quietly revert the branch.

Ask before you commit changes that are not yours to judge. Push the branch when it is not pushed
yet (`git push -u origin HEAD`). Read every commit on the branch, not the last one only.

## Feedback on the issue

The comment compares what the issue asked for with what was built. Those comments are the record
that later issues are written from, so a vague issue gets named as vague.

Skip this part when `issue_tracker_skill` is `none`, or when the branch name holds no issue key
(a token like `KD-0041`).

Find and read the issue through the tracker skill. An issue key is not its database id: search
by the key and let the tracker resolve it. For Kendo, whose server serves the default tracker
skill `kendo-mcp`: `search-issues-tool` with the project id from `issue_tracker_project_id` and the
key as the query, then the resource `kendo://issues/{id}`, then `add-comment-tool`. Another
tracker skill has its own calls for the same three things.

```markdown
## Feedback

### What was done
- [short summary of the actual implementation]

### Difference from description
- [deviations from the description or the acceptance criteria, or "No deviations"]

### What was missing or unclear
- [missing context, vague criteria, wrong assumptions, scope that played out differently]
- [or "Description was clear and complete"]
```

Be specific: "criterion 3 did not say what an empty list shows" helps the next issue, "the
description was unclear" does not. Say so when the description was clear. Two to five lines per
section.

Post the comment once per PR. On a refresh of an open PR, post a new one only when the branch
moved further away from the issue.

## The body

```markdown
## Summary
- what the PR does and why, from every commit on the branch

## Decisions
- Chose X, because Y. Rejected: Z, because W.

## How it was tested
- the checks that ran, each with its result
- what was run for real, and what it answered

## Risk and revert
- what could break, and for whom
- how to take the change back

## Screenshots
<!-- only when the branch changes frontend files -->

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

- **Title:** what the change does, under 70 characters, in the project's own style.
- **Decisions** holds what the reviewer must honour and cannot see in the diff: a tradeoff, an
  accepted risk, a deviation from the issue, something left out on purpose. One line each, with the
  option that lost. They come from the plan's agreement and from what the build decided. Name who
  decided: a choice the session made is not written as the developer's. A decision nobody made is
  not written at all. When there is none, the section says "None: the change follows the issue as
  written."
- **An accepted risk names what is given up**: the deferral, the ticket that tracks it, or the
  cost that was accepted. A sentence that only describes the code waives nothing for a review bot
  that reads the body as a record.
  [`crit.md`](../shepard/references/reviewers/crit.md) has the rule for crit.
- **Keep the body short.** A review bot may read only its first part: crit reads 8,000 characters.
- **How it was tested** holds proof, not intent. A check that could not run is named with its
  reason. For a bug fix it names the test that failed before the fix and passes after it, and the
  reproduction that was run again.
- **Risk and revert** is two lines for most changes. A migration, a changed contract or a deleted
  column says what a plain revert of the PR would not undo.
- The first four sections are always there, so a reviewer finds them in the same place on every PR.

### Screenshots

A branch that changes what the app shows gets a look in the browser before its PR opens, and the PR
shows what was seen: one before/after image per changed screen. The look catches a broken screen
before a reviewer has to. Check whether this part runs:

```bash
git diff --name-only origin/<base>...HEAD -- '*.vue' '*.tsx' '*.jsx' '*.css' '*.scss' '*.blade.php'
```

Empty output: no `## Screenshots` section. Otherwise the body always gets one, with screenshots or
with one line that says why there are none, so that a skipped look is visible to the reviewer.

Follow [`pr-screenshots.md`](../../references/pr-screenshots.md): Look, then Record, then Attach.
Order matters here. Record swaps in the base branch's files, which is safe only when every change
is already pushed. The setting `CORE_SKILLS_PR_SCREENSHOTS` (see the reference) decides which
screens are taken. The browser reference is the file `references.browser` names in
`.claude/project-context.md` (template:
[`browser-reference-template.md`](../../references/browser-reference-template.md)).

- Look finds a broken screen, or a console error the browser reference does not list as expected:
  stop before the PR opens and say what you saw.
- New PR: the section Attach writes goes into `gh pr create`, with one `--attach` per file.
- Open PR: Attach compares the body's entries with the diff, keeps the screenshots that are still
  current and retakes only the stale ones.

## Open it

```bash
gh pr create --base <base-branch> --title "PR title here" \
  --attach '.playwright-mcp/pr/feat-status-column/customers-index--admin.png#Admin, /customers: the new status column. Before: main @ 9f8e7d6, after: this branch @ 1a2b3c4' \
  --body "$(cat <<'BODY'
## Summary
- Adds a status column to the customer list, so support sees a blocked account without opening it.

## Decisions
- Chose a computed column over a stored one, because the status follows two other fields. Rejected: a stored column with a backfill, because it can go stale.

## How it was tested
- `CustomerListTest`: the new case "shows blocked status" failed before the change and passes now.
- Opened /customers as admin on the local stack: the column shows for all three seeded statuses.

## Risk and revert
- The list query gains one join. Reverting the PR removes the column; nothing is migrated.

## Screenshots

<!-- shot screen=customers-index role=admin sha=1a2b3c4 base=9f8e7d6 files=resources/js/pages/Customers/Index.vue -->
![Admin, /customers: the new status column. Before: main @ 9f8e7d6, after: this branch @ 1a2b3c4](.playwright-mcp/pr/feat-status-column/customers-index--admin.png)

🤖 Generated with [Claude Code](https://claude.com/claude-code)
BODY
)"
```

Return the PR's URL.

## Refreshing an open PR's body

When a PR already exists for the branch (`gh pr list --head "$(git branch --show-current)"`),
change its body section by section. `gh pr edit --body` replaces the whole body, so a string that
holds one section wipes all the others. Build the new body from the old one, every time.

A section starts at its heading at the start of a line; the same words inside a sentence do not
count. It runs until the next `## ` heading at the start of a line, the `🤖 Generated with` footer
line, or the end of the body, whichever comes first. The footer is never part of a section:
Screenshots is usually last, and a splice that ran to the end of the body would drop the footer.

1. `old=$(gh pr view <n> --json body --jq .body)`
2. List every `## ` heading in `$old`.
3. Build `$new` from `$old`. For each section this run changed, replace from its heading up to the
   section's end. A section the old body lacks is inserted in the order of the template above.
4. Check that every heading listed in step 2 is still in `$new`. A missing one means the splice
   went wrong: stop, and do not write the body. This also keeps a section this skill does not
   know, such as one a person added or an older version wrote.
5. `gh pr edit <n> --body "$new"`, plus one `--attach '<path>#<caption>'` per new screenshot. A
   kept screenshot is not attached again: its image line already holds the uploaded URL.

What a refresh changes:

- **Summary**, when the push changed what the PR does.
- **Decisions**, when a decision was added: a tradeoff accepted in review belongs here, where the
  next reviewer reads it. Add lines; do not remove one a reviewer already read, unless it was
  reversed, and then say so in the line.
- **How it was tested**, when new checks ran.
- **Screenshots**, when Attach changed it. Use the section Attach wrote, which already holds the
  entries it kept.

`/core-skills:shepard` and `/core-skills:build` use this same recipe when they push to an open PR.
