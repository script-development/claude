---
name: fix-bug
description: >
  Fix one bug, from its report to an open pull request: reproduce it, check that it is still on
  the base branch, find the root cause, propose the fix and wait for the developer's yes, then fix
  it under a test that failed because of the bug. The root cause goes on the issue and the proof
  into the PR body. Use it when the developer wants a bug fixed or debugged, or picks up an issue
  of type bug. A feature, or a fix that needs design work, goes to /core-skills:plan-feature.
---

# Fix a bug

Take one bug from its report to an open pull request.

**Done means:**

- the bug is reproduced, and it is still on the base branch;
- a test fails because of the bug and passes after the fix. When no test can hold the bug, the
  recorded steps are run again in the running app instead;
- the root cause is recorded on the issue, or in the PR body when there is no issue;
- the PR is open, with the proof under `## How it was tested`.

A fix without a reproduction is a guess. A change can look right, pass the linter and turn a test
green without touching the defect that was reported. So three things happen in a fixed order, and
the rest is yours to arrange:

1. **Reproduce before you diagnose.** Until the bug shows on demand, a plausible cause and the
   real cause look the same, and nothing can prove the fix later.
2. **The developer's yes before the fix.** The proposal is the cheap moment to catch a wrong
   diagnosis or a wrong choice of fix: no diff exists yet.
3. **The failing test before the fix.** A test that was never seen failing says nothing about the
   bug.

Project facts come from `.claude/project-context.md`; this plugin's README explains the file. This
skill reads `issue_tracker_skill`, `integration_branch`, `references.hazards`,
`references.browser`, the Gates table under Worktrees and the Accepted failures under Review. A
missing file or field means the default named below, or that the step which reads it is skipped.

## The issue and the branch

The developer names the bug with an issue key, a link or a description. With nothing given, take
the key from the branch name, and ask when the branch has none.

- **Read the issue through the tracker skill** that `issue_tracker_skill` names. Unset means
  `kendo-mcp`, when that skill is installed. `none` means the project has no tracker: the
  developer's description is the report. A bug without an issue is handled the same way.
- **Look the issue up by its key.** A key is not the tracker's id: `PROJ-0343` is not issue 343.
- **Read the comments and the attachments too.** The stack trace or the screenshot is often
  there, not in the description.
- **A feature or a task is not for this skill.** Say so, and point at `/core-skills:plan-feature`.
- **Work on a branch for this bug**, cut from the integration branch. `/core-skills:worktree` cuts
  one in a checkout of its own. On a branch that belongs to other work, ask before you go on.

`<base>` below is the integration branch: `integration_branch` when set, else the first of
`origin/development` and `origin/develop` that exists, else the remote's default branch
(`git symbolic-ref refs/remotes/origin/HEAD`). The remote default alone is wrong in a project
where work merges into another branch than the one production ships from.

## Reproduce

Read the code the report touches before you pick a way to reproduce. You cannot show that a
feature misbehaves without knowing what it is meant to do.

Then hold the issue's expected behaviour against that code. A reporter describes a symptom in a
user's words, and the feature may already do something the report does not know about. When the
two contradict, ask the developer which one is right before you write a test: a test written on
the report's wording fixes a contract that nobody agreed to.
[`references/repro-paths.md`](references/repro-paths.md) lists the common gaps.

The kind of bug decides the reproduction:

| The report gives you | Reproduce with |
|---|---|
| Wrong behaviour, cause unknown | a test that fails for the reported reason (the default) |
| A stack trace, an error log, or a line that is plainly wrong | the trace as evidence, then a test that fails with the same error |
| Something that shows only in the running app: rendering, animation, timing, two tabs, one browser | the steps, run in the running app |
| "It's broken", with no specifics | nothing yet: ask for the steps, the role and the data |

[`references/repro-paths.md`](references/repro-paths.md) says when each kind applies and what to
write down for it. Write the reproduction down as soon as it works: the command or the steps, what
should happen, and what happens instead. The proposal, the issue comment and the PR body all quote
it, and a fresh agent can run it.

If the bug does not reproduce, stop and ask for more context. Do not go on with "probably this".

## Check the base branch

Fetch `<base>` and check that the bug is still there before you look for its cause. A branch that
has diverged can show a bug that someone already fixed.

- `git diff --quiet HEAD origin/<base> -- <the files the reproduction runs through>` exits 0: the
  code is the same, so the bug is on the base.
- It exits 1: update the branch from the base and reproduce again. Or check the base's version of
  those files out, run the reproduction, and put the branch's version back.

When the bug is gone on the base, stop. Tell the developer which commit fixed it
(`git log origin/<base> -- <files>`), with its PR when you can find it. Updating the branch is the
fix then, not a second patch.

## Diagnose and propose

Find the root cause. Then tell the developer what is wrong and how you would fix it, and wait for
their yes. Until the yes, edit no shipping code. Tests and tagged debug logs are fine.

[`references/diagnose-and-propose.md`](references/diagnose-and-propose.md) holds the method:
compare several hypotheses before you settle on one, tag debug logs so one grep removes them,
separate the settled parts of the fix from the real choice, and how to shape the proposal and ask
for the yes. A trace that names the line needs little of it: the proposal for a typo is one short
message.

When the project keeps a hazards file (`references.hazards`), read it before you propose. It lists
the defect shapes that came back in this repo, each with the seam or gate that ends it. A root
cause that matches one is fixed at that seam, and the match goes into the proposal.

Three findings end the work here. Tell the developer, with the `file:line` or the issue that shows
it, and let them decide:

- **Not a bug.** The feature already handles the case, or the report describes intended behaviour.
- **A duplicate** of a defect that is already fixed or already tracked.
- **A failure the project chose not to guard against**: one listed as not defended in
  `.claude/project-context.md` › Accepted failures. The fix would be the guard the project ruled
  out.

**A fix that changes more than the bug needs a plan first.** The signal is in the root cause: it
shows a missing mechanism, or every candidate changes behaviour outside the defect or needs design
choices across several parts. Say so in the proposal, and take the root cause to
`/core-skills:plan-feature`.

## Fix

When the reproduction is not a test yet, write the failing test now and see it fail. Then build
the fix the developer said yes to.

- **The yes covers that fix.** When new evidence contradicts the root cause or makes the approach
  unworkable, stop, correct the root cause and propose again. Do not switch in silence.
- **Keep the diff to the bug.** No renames, cleanups or refactors beside it: a small fix is cheap
  to review and cheap to revert. What else you saw goes into the issue comment as a follow-up.
- **The project's testing skill**, when `.claude/project-context.md` › House rules names one for
  the side you touch. Without one, read the tests beside your change and match them.
- **Remove the debug logs** before the last commit. Grep for the tag.

## Prove the fix

The proof is the reproduction, run again when the fix is finished.

**A test holds the bug.** The test that failed now passes, and the fix did not change the test.
That is the proof, and no second check of the reproduction is needed. Read the run, not only its
colour: a test that errors in its setup shows nothing, and a collection error registers zero tests
and still looks green. Judge the run by its exit code and its summary of test files. Then run the
narrow checks for the side you touched, from `.claude/project-context.md` › Gates. Without that
section, use the project's single-run test command for the area, never a watch mode: a watch
process does not return.

**No test can hold the bug.** Rendering, animation and timing in the running app are the usual
cases. Source code does not show how a screen renders, so a look is the only check. Run the
recorded steps again in the running app, with the Look part of
[`pr-screenshots.md`](../../references/pr-screenshots.md): the login, the 2FA traps, the console
check. It needs the browser reference that `references.browser` names. Without that reference or
without browser tools, and for what the tools cannot show, the developer runs the steps and
confirms. For an intermittent bug, one clean run means little: note how often the steps showed the
bug before the fix, and run them often enough after it for a clean result to count.

**A fresh agent, when it is worth it.** The session that wrote the fix expects it to work, and
reads an unclear result that way. When no test holds the bug, and the result takes judgment (does
the animation still stutter, does the layout look right) or many steps, hand the recorded
reproduction to one fresh agent. Give it the steps, what should happen, what happened before the
fix, and the browser reference. Leave the root cause and the diff out. It answers one question,
whether the bug still shows, and says what it saw at each step. It gives no score and reviews
nothing else, and it runs once. When a test holds the bug, or the look is one plain observation,
skip the agent: it would repeat a proof you already have.

When the bug still shows, the fix or the root cause is wrong. Go back to the diagnosis; another
fix needs another yes. Open no PR for a bug that still reproduces: the issue would read as solved
while the bug is live. When the proof cannot run here (a missing service, missing data), tell the
developer what is missing, and do not call the fix proven.

## Record the root cause

Post one comment on the issue, through the tracker skill. The root cause is the part a later
reader cannot get from the diff. The comment holds:

- the root cause: the mechanism, not the symptom, with `file:line`;
- the reproduction, as you wrote it down;
- the fix that was chosen, in a line;
- follow-ups: what else you saw, and one specific line when the diagnosis showed a structural
  cause, such as no seam to test at, or the same kind of bug at one boundary again. Leave that
  line out after a mechanical fix: a note after every typo is noise.

When the project has no tracker or the bug has no issue, the root cause goes into the PR body
under `## Summary`.

When the work ends before a fix (not a bug, a duplicate, a no from the developer), post the
comment all the same, with what you found. The next person then starts from the diagnosis.

## Open the PR

Open the PR with `/core-skills:pr`. The title names the defect, not only the issue key. Give it
this for the body:

- `## Summary`: the defect and the fix, in a paragraph a reviewer can read without the issue.
- `## Decisions`: only when the developer chose between real candidates. The fix that was chosen,
  why, and the candidate that lost.
- `## How it was tested`: the test, with its path, its name and the command; that it failed before
  the fix with the reported symptom and passes after it; and the reproduction that was run again,
  with its result and who ran it (this session, a fresh agent, or the developer).

`/core-skills:pr` puts a screenshot of each changed screen in the PR, following
[`pr-screenshots.md`](../../references/pr-screenshots.md). That screenshot is of a fresh page
load. When the bug shows only after steps, say under `## How it was tested` what the look showed
after those steps.

Commit in the project's own message style. `.claude/project-context.md` § Enforced rules says
which rules this project holds without exception on the way to the PR.

Then report the PR's URL and what you could not check. `/core-skills:shepard` drives the PR from
there.

## When no developer is at hand

An unattended session stops at the same points as any other: the report contradicts the code, the
bug does not reproduce, it is gone on the base, it is not a bug, or the proposal waits for its
yes. Send the question to whoever gave the session its task. When nobody can answer, post what you
have as a comment on the issue: the reproduction, the root cause, the proposal and the open
question. Then stop before the fix, and say in your final message what you are waiting for.
Without a tracker, the final message carries all of it.
