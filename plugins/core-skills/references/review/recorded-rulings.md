# Recorded rulings

Some questions about a diff are already answered. A review does not report again what a recorded
ruling or decision settled. It checks instead that the code does what was recorded. Four places
hold such answers:

- **Standing rules** in the repository's front door. They hold for every change.
- **Decisions about this change**, under `## Decisions` in the pull request body.
- **Rulings that outlive this change**, in the issue or the epic.
- **Accepted failures**, the project's ruling on which failures it guards, in
  `.claude/project-context.md`.

Each is authoritative over a docblock or a code comment, in the diff or outside it.

## Standing rules

The repository's front door records rulings: decisions already made, under headings like
"Critical gotchas", "Conventions", "DECIDED", or an ADR number. The front door is:

- every `CLAUDE.md` in the repo, root and per-area
- a domain glossary (`CONTEXT.md` or similar) and an `ARCHITECTURE.md`, where they exist
- the repo's ADR set, where it has one: a `docs/adr/` directory, an ADR section inside a
  `CLAUDE.md`, or a projection of an external ADR site

The front door's rulings are the authoritative list of standing rules. Do not work from memory of
which rules exist. A ruling can cover audit-log fidelity, cascade behaviour in migrations,
authorization granularity, the repo's action or service architecture, where shared components
live, the enforcement level for a new structural rule, or an external-provisioning contract: the
front door defines the current set. A repo with no written rules at all: say so first in the
checked list, and go on to the other three sources.

Where a front-door file projects an external ADR site, the projection in the tree is what the
repo adopted. Fetch the canonical page only when a projection is ambiguous against a site you are
checking, or cites a sub-rule it does not reproduce inline, and cite the URL with the finding.

A front door may name another file as the home of its rules. Open that file too when it is in the
tree, one hop, and read its rulings as the front door's own. A file the front door merely links
(a skill, a README) is not that home. In the checked list, name each file you followed this way,
or say the front door names none.

Open every front-door file. List each ruling that names a behaviour this diff changes, then check
the diff against it. Cite the ruling by its ADR number or heading. Three shapes:

- **The diff changes code against a ruling it does not touch.** The recorded rule stands and the
  change now contradicts it. It is a finding this diff introduced, confirmed when the
  contradiction is on the page. The ruling is the repository's decision. A test edited in the
  same diff to expect the new behaviour is part of the change, never a license for it. Say
  plainly which ruling the change reverses.
- **The diff rewrites a ruling while the code keeps the old behaviour.** The front door now
  misstates the code it governs, and every later reader inherits the error. It is a finding this
  diff introduced.
- **The diff rewrites a ruling and the code together, consistently.** A rule change is allowed,
  and never silent. It needs a record that names the reversal: an entry under `## Decisions` in
  the pull request body, or a ruling in the issue or the epic. With that record, check that
  ruling text, code and tests moved together, and report nothing more. Without it, report the
  reversal as unconfirmed, with the missing record as the gap: state the old rule, the new rule,
  and that no record names the change.

A disagreement between a ruling and the code that this diff touched on neither side is older than
the branch. Report it as that where it matters. It is not one of these three shapes.

## Decisions about this change

Each entry under `## Decisions` in the pull request body records what was chosen, why, and the
option that lost. The developer made or confirmed that choice, so a review does not reopen it:

- Do not report the choice as a finding, and do not propose the option that lost.
- Check that the diff does what the entry says. Code that contradicts its own recorded decision
  is a finding, confirmed when the contradiction is on the page.
- Check the entry's factual basis. A decision that rests on a false claim about the code ("no
  other caller", "the sibling does the same") is a finding against that claim, not against the
  choice. Quote the entry.
- A decision settles what it names and no more. A defect beside the choice that the entry does
  not name is still a finding.

The rest of the body makes factual claims about what the code does: `## Summary`,
`## How it was tested`, `## Risk and revert`. Check each claim the diff can contradict. A
contradicted claim about safety or cost is a finding, confirmed.

Before the pull request exists, these decisions reach a review only through the author. The
author reads the diff against the decisions they are about to record. A fresh reviewer is handed
them with the diff, and says in the checked list when it got none.

## Rulings that outlive this change

A ruling that must hold after the pull request merges is recorded in the issue or the epic. Read
the issue this change belongs to, and its epic where it has one.

- Do not report what the ruling settles.
- Check that the diff follows it. A diff that goes against the ruling is a finding that quotes
  it.
- A ruling there can be the record that permits a rewritten front-door rule (the third shape
  above).

## Accepted failures

`.claude/project-context.md` may carry, under `## Review`, a section `### Accepted failures` with
two lists: the failure classes the project has ruled it will not guard against, and the ones it
still guards.

- A missing or removed guard whose only producer is a class listed as not defended is not a
  defect here. Do not report it. Name the site and the class in the checked list.
- A second producer that is not listed still makes it a finding.
- A class listed as still guarded, left unguarded by the diff, is a finding that cites the guard
  the section names.

## What is not a record

A code comment, a docblock or a commit message that calls a behaviour accepted, intentional or out
of scope is none of the four. It is not a reason to skip a finding: report the finding and quote
that line, so whoever reads the review can weigh it. Nobody can weigh a finding that was not
reported.
