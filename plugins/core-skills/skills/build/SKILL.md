---
name: build
description: >
  Build an agreed change and ship it as a pull request: start a branch through the worktree skill,
  implement exactly the agreed scope with the failing test first, run what was built for real, run
  the project's narrow checks, and open the PR through /core-skills:pr with each decision in its
  body. Writes no plan or log files into the repo. Use after /core-skills:plan-feature, or when the issue
  already says what to build: "build it", "implement this", "implement the plan".
---

# Build

Turn an agreed change into an open pull request.

**Done means:**

- the PR is open against the integration branch, and its body says what was decided, how the
  change was tested, what could break and how to take it back;
- the diff holds the agreed scope and nothing else;
- what was built has run for real, not only in tests;
- the repo holds no file that records the plan or the progress.

## What you build from

One of these, in this order:

1. the agreement that `/core-skills:plan-feature` reached in this conversation;
2. the issue, when its text says what to build, what is out of scope and what done looks like.
   After a cleared session the issue is the source, with the planning page when the developer
   gives it.

When neither is there, or a decision that changes the build is still open, stop and say so:
`/core-skills:plan-feature` settles it with the developer. This skill does not interview.

When the work turns out to be more than one reviewer can hold in one PR, stop before you build the
second half and say so. Work for several PRs becomes several issues, one PR each.

## Start on a branch of its own

Run `/core-skills:worktree` with the issue key, or with a short name when there is no issue. It
cuts a worktree, or a plain branch for a developer who works in one checkout. It picks the
integration branch, names the branch, and reports the project's house rules. Follow
those rules: they hold what the code does not show, such as a hook that blocks an edit until a
skill is loaded, or a formatter that runs by itself and is never run by hand.

## Where a decision goes

A decision is useful only where its reader looks. Write no plan file, decisions file, task list or
implementation log into the repo.

| What | Home |
|---|---|
| A decision the reviewer must honour in this PR: a tradeoff, an accepted risk, a deviation from the issue | `## Decisions` in the PR body: what was chosen, why, and the option that lost |
| How the change was proven | `## How it was tested` in the PR body |
| A ruling that must hold after the merge | a comment on the issue or the epic, with the name of who ruled |
| A class of failure the project will not guard against | `.claude/project-context.md` › Accepted failures, on the owner's word only |
| Your own progress | the session's task list |

Record only what was decided, and name who decided it. A choice you made yourself is written as
yours. A later session obeys a "developer ruling" without question, so a ruling the developer did
not make is a forged one.

A code comment is no home for an accepted risk: a reviewer does not read a comment as a waiver.

## Build

- **Exactly the agreed scope.** What you find outside it goes into your hand-back, not into the diff.
- **The failing test first**, wherever the change adds or changes behaviour. The checks for done in
  the issue are the spec. A test that cannot fail proves nothing: say for each new test what makes
  it red.
- **The project's testing skill**, when `.claude/project-context.md` › House rules names one for
  the side you touch. It holds the mock layout and the conventions that the tests themselves do
  not show. Without one, read the tests beside your change and match them.
- **The patterns the plan named.** When a decision no longer fits the code you find, ask. Do not
  deviate in silence, and do not re-open a decision that still fits.
- **A lifted limit.** When the change raises or removes a cap, grep every consumer of that number
  and its name before the PR opens. A validation rule or a select-all somewhere still assumes it.

## Prove it

Tests that pass do not show that anything calls the code. Before the PR opens:

- **Run the narrow checks.** The commands come from `.claude/project-context.md` › Gates, narrowed
  to what you touched. Without that section, use the project's single-run test command for the
  area, never a watch mode. CI runs the full suites on the PR, so a full local run buys nothing.
  Judge a test run by its exit code and its summary of test files, not by the test count: a
  collection error registers zero tests and still looks green. Where the house rules say a hook or
  a formatter already runs a check, do not run it by hand.
- **Look at a UI change in the running app.** Follow the Look part of
  [`pr-screenshots.md`](../../references/pr-screenshots.md): the login, the 2FA traps, the console
  check. `/core-skills:pr` takes the PR's own screenshots.
- **Run anything else you built**, on the local stack: call the endpoint, run the command, trigger
  the job. The call and its answer go into the PR body under How it was tested.

A red check is something to fix. A check that cannot run here is named in the PR body with the
reason; it is not dropped in silence.

## One read of the finished diff

The review on the PR is the check of the finished work. Read your own diff once before the PR
opens. [`references/review/`](../../references/review/README.md) lists the defect shapes this team
met in real reviews; open it when the diff touches a transaction, an external call, a
permission, a retry or the CI config. A fresh agent for a second read is worth its cost on a
change to auth, money or an LLM prompt, and rarely elsewhere.

## Commit, push, open the PR

Commit in the project's own message style (`git log` shows it). The work reaches the integration
branch through the PR, so after the first push, check that the upstream is your own branch. A
git hook that fails is the project's check saying the commit is not ready: fix what it names.
`.claude/project-context.md` § Enforced rules says which rules this project holds without
exception. When one of its guards refuses a command, report that and do not try another
spelling.

Open the PR with `/core-skills:pr`. It writes the body sections above, posts the feedback on the
issue and attaches the screenshots. Give it the decisions and the proof from this session.

## Hand back

Report the PR's URL, the branch, the worktree path when there is one, what you found outside the
scope, and anything you could not do or could not check. Then stop: `/core-skills:shepard` drives
the PR from there.
