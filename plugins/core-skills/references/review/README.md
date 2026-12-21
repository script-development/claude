# Review reference

The defect shapes this team met in real reviews, sorted by subject. A diff rarely shows them: most
are something missing, something outside the diff, or a path no test takes. Hold a finished diff
against the files below to find them.

Any review can read this reference: a review command the developer runs, a fresh reviewer agent,
or the author's last read of their own diff. It assigns no roles and gives no score. A review that
used it is done when it has a list of findings and a checked list (below).

## When to read it

Read it once, on finished work: the diff is complete and its gates are green. An unfinished diff
still lacks the halves these files look for (the teardown, the listener, the test), so a review in
the middle of the work reports what the author already plans to write.

After a fix, hold the fix against the files it touches. Do not run the whole reference again.

The author's own read is enough for most diffs. A fresh reviewer agent is worth its cost when the
author's assumptions are the risk: the diff adds or moves an entry point, touches authorization,
money, a transaction or data already in place, or the author has worked in it so long that they
read what they meant instead of what is there. Give that agent the diff, this reference and the
recorded decisions, and leave out your own conclusion, so its read is not anchored on yours.

## The files

Read the files whose subject the diff touches. A file whose subject the diff does not touch gets
one line in the checked list, with the reason.

Does the change fail without anyone being told, or permit what the base refused?

- [`security-cost-surface.md`](security-cost-surface.md): the guards on every entry point the diff
  adds or moves, untrusted input reaching a language-model prompt, and guards that got weaker
  between base and head.
- [`runtime-data-flow.md`](runtime-data-flow.md): a blanket transform that mangles data, untrusted
  input driving unbounded work, a catch that is too wide, and failures nobody learns of.
- [`contract-boundary.md`](contract-boundary.md): outside data entering typed code unchecked, two
  artifacts that disagree on one shape, and what runs inside a transaction.

Does the changed code do the wrong thing on a path the tests never take?

- [`runtime-state-simulation.md`](runtime-state-simulation.md): the paths a happy-path test skips,
  such as the second iteration, the partial path, the row that already exists, the absent value,
  the second actor and the UI runtime.
- [`sins-of-omission.md`](sins-of-omission.md): what the change obligates but does not contain,
  such as the cleanup, the consumer of a new case, the covering test, the promised behaviour, the
  sentence in the docs that the change made false, the backfill and the operational trail.
- [`test-disciplines.md`](test-disciplines.md): only when the diff changes a test file. Edited
  assertions, weakened tests, and test names that claim more than the assertions pin.

Does the change contradict something written down?

- [`recorded-rulings.md`](recorded-rulings.md): the repo's standing rules, the decisions recorded
  for this change, and the project's Accepted failures. What a review does not report again, and
  what it checks instead.
- [`sibling-precedent.md`](sibling-precedent.md): the code in the repo that already solves this
  shape.
- [`ci-config-awareness.md`](ci-config-awareness.md): which CI gates the diff arms, and which never
  run on what it touches.

Most files work as a census where a census is possible: list the items first, then check each
item against the same questions, then cite the line that answers each question.

The examples name common stacks (a request-validation layer, an ORM, a reactive store) to make a
shape recognisable. They are shapes, not a stack requirement. Map each to what this repository
uses. Where a shape has no analogue here, say so in the checked list and do not manufacture one.

## What the project adds

Two optional parts of `.claude/project-context.md` fit a review to the project:

- **The hazards file**, at the path its `references.hazards` key names. It lists the defect shapes
  that reached review in this repo more than once, each with the seam or gate that ends it. A
  listed shape the diff repeats is a finding that cites the row.
- **Accepted failures**, under `## Review`. It lists the failure classes the project has ruled it
  will not guard against, and the ones it still guards.
  [`recorded-rulings.md`](recorded-rulings.md) says how a review uses it.

## What counts as a finding

A finding is a defect pinned to a file and a behaviour. It says:

- **Where the defect lives**, as `file:line`, not the nearest changed line. A defect whose home is
  outside the diff is still a finding, at its home.
- **The mechanism**, not the category: "X overwrites Y when Z", never "potential race". A
  concurrency claim names both actors and the window between them.
- **The consequence**: what breaks, for whom, on which path.
- **The trace**: the path followed or the probe run. Keep it apart from the conclusion, because a
  conclusion fused with its trace borrows the trace's authority without its support.
- **What the harm needs** before it occurs: nothing (it is present as written), a runtime
  condition (a flag, data, an environment), a further code edit that has not happened, or a
  runtime path that does not exist.
- **Where the line came from**: this diff wrote it, it is unchanged code the diff interacts with,
  or it is older than the branch.
- **Confirmed or unconfirmed.** Confirmed means the path was traced and the defect holds at this
  head. Unconfirmed means a real concern that could not be fully verified, with the gap named:
  what would prove the claim.

How to settle the last three:

- An incomplete trace is a reason to say unconfirmed, never a reason to drop the finding. A real
  mechanism whose last hop could not be proven is reported with that hop named.
- A condition is not a gap. "If two users do this at once" is a runtime condition that can be read
  from the tree: the finding is confirmed, and it needs that condition. Unconfirmed is for a fact
  that could not be read from the tree.
- A confirmed claim of absence ("never", "no path does X", "no other caller") traces every path,
  framework and base-class indirection included. One unreadable path makes it unconfirmed.
- Ground every claim in the tree. A file that is not in the tree cannot confirm anything.
- Grep before believing "only caller", "unused" or "safe to remove", wherever the claim appears.
- Check the version before the diff before calling something missing. A guard, teardown or
  convention the diff removed was introduced by the diff, and weighs more than one that was never
  there.
- Report a defect older than the branch as that. A diff that narrows an older defect is an
  improvement with a residual: the residual is older than the branch even when its code is new.
  Name the narrowing.

These are not findings:

- What a gate already reports. Types, lint, coverage, architecture tests, static analysis and
  dead-code checks fail on their own, and the repo's gates and suites are CI's to run. A review
  does not run them again. A read-only probe of the changed logic is not a suite.
- Formatting, style preference, type-narrowness and coverage percentages. A missing test for new
  observable behaviour is not a percentage: the covering-test rule in
  [`sins-of-omission.md`](sins-of-omission.md) makes that gap a finding.
- A concern that cannot be pinned to a file and a behaviour. "Be careful here" is never a finding.
- What a recorded decision settled, and a guard against a failure the project does not defend
  ([`recorded-rulings.md`](recorded-rulings.md)).

## How much to report

Zero findings is a valid result. Two mistakes are symmetric: inventing findings to look thorough,
and rationalising a pass. An attack the diff survives, reported as survived, is a real result. One
decisive counterexample beats a list of maybes.

In the reviews this reference was drawn from, roughly a quarter of the branches had a finding
that had to be fixed, and on close to half of the branches one of the three questions above had
no finding at all. A review that demands a fix on most branches has let its bar slip: a finding
the author may reasonably skip is not a required fix.

Separate the findings that need a design call from the unambiguous defects. Only the first kind is
a question for the developer.

## The checked list

End a review with a checked list beside the findings: one line per file of this reference, naming
what was enumerated for it (the files opened, the paths traced, the callers grepped) or why it
does not apply, plus every line a file itself asks for. A review with no findings needs the list
most: a clean pass is a claim about what was checked, not a silence. A completeness claim ("every
caller", "no other path") belongs there only with the enumeration behind it.

The checked list is also where a review reports what it could not do: a diff base that did not
resolve, a file outside the tree, a pull request body or an issue it could not read. Say it there
instead of reviewing around it in silence.

## Changing this reference

Each rule has one home. Edit a rule in its file, and link to it from a skill instead of restating
it: a second copy drifts.
