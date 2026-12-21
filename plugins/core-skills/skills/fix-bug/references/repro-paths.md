# Reproduce: the three kinds

A reproduction is something you can run or walk through that shows the defect. It is run again
after the fix, and that second run is the proof. This file says how to check the report first,
when each kind of reproduction applies, and what to write down for it.

## First: check the report against the feature

Read the issue's expected behaviour and its steps against the feature they touch. The reporter
writes in a user's words, and the code holds the maintainer's model. Common gaps:

- A line says "X should always do Y", but the feature already has a gesture that overrides Y, such
  as a multi-select. The line may describe the reporter's symptom, not the behaviour the team
  wants.
- A line uses a name that looks like a code identifier and means something else to the reporter:
  "the selected report" in the issue, a `selectedReports` list in the code.
- Two lines contradict each other once the feature is used the normal way.

When you see one of these, write no test yet. Put the contradiction to the developer in plain
words, and ask which model is the right one:

> The issue says "X should always do Y". The feature has gesture Z, which overrides Y in case W.
> Is that line the behaviour we want, or the reporter's way to describe the symptom?

A test written before the answer asserts a contract the developer never agreed to, and the
diagnosis then has to take the assertion back.

## A failing test (the default)

Write a test that fails on the branch for the reason the report gives, and passes after the fix.
Use it whenever the cause is unknown: to write the test you must say what the right behaviour is,
and that is half of the diagnosis.

- The test must fail for the reported reason. Read the failure message: a test that fails on its
  own setup, or on another assertion, tests something else.
- When the project has a testing skill for the side you touch, load it before you write the test.
- The same test stays in the PR. Once the fix turns it green, the bug cannot come back unseen.

Write down:

> **Failing test:** `<path to the test file>`, `<test name>`
> **Run with:** `<the exact command>`
> **Fails with:** `<the assertion message>`

## A clear diagnosis (a trace names the line)

Sometimes the diagnosis is done for you: a stack trace that points at a line, a typo you can see,
a missing null check in a recent diff. The trace is the evidence that the bug is real, so the hunt
for a cause is skipped. The test is not: write a test that takes the same path, see it fail with
the error the trace shows, then fix. A test that fails another way does not cover the reported
defect.

This kind applies only when both hold:

- the issue gives a stack trace, an error log or a concrete `file:line`, or the defect is a typo,
  an off-by-one or a missing null check that anyone can see;
- the fix is mechanical: it needs no design judgment.

What it skips: the list of hypotheses, the long proposal, and the follow-up line about structure.

Write down:

> **Evidence:** `<the error>` at `<file:line>`, thrown when `<the condition>`.
> **Test:** `<path to the test file>`, `<test name>`, run with `<the exact command>`

## Steps in the running app (rendering, timing, two tabs, one browser)

Some bugs show only in the running app: a visual glitch, an animation, a key pressed at the wrong
moment, two tabs at once, one browser. Write the steps so that someone who has not seen the bug
can follow them:

> **Steps:** open project settings, Team. Click Invite. Press Escape while the dialog opens.
> **Expected:** the dialog closes and the backdrop goes.
> **Actual:** the backdrop stays.

Then run them:

- **With a browser reference** (`references.browser` in `.claude/project-context.md`) and browser
  tools in the session: follow the Look part of
  [`pr-screenshots.md`](../../../references/pr-screenshots.md) and walk the steps yourself.
- **Without them:** ask the developer to walk the steps and confirm what they see.

A look through browser tools can miss a bug that depends on timing: a key pressed in the middle of
an animation, two tabs that act at once. When the steps do not show the bug under the tools, that
is not "cannot reproduce". Ask the developer to run them by hand.

Once the cause is known, check again whether a test can hold it. The glitch on screen often has a
state behind it that a test can assert, and then the failing test comes before the fix as usual.
When no test can hold the bug, these steps are the proof: they are run again after the fix.

## Cannot reproduce

Stop. Ask for more context: the steps, the browser, the tenant, the role, the state of the data.
Do not go on with "probably this": a fix for a bug you never saw cannot be proven.
