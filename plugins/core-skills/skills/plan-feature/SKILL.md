---
name: plan-feature
description: >
  Plan a change with the developer before any code is written. Reads the code first, asks only the
  questions whose answer changes the build (each with a recommended option), then makes one
  planning page for the developer, in plain language and with pictures, and ends with one
  question: build now or stop. Writes no plan files into the repo. Use when a feature, a refactor
  or an approach needs pinning down before implementation: "plan this", "let's plan", "how should
  we build this", "grill me", or a change that touches several layers.
---

# Plan a feature

Reach one precise, shared picture of a change before any code is written, so that nobody builds
the wrong thing with confidence.

**Done means:**

- every decision that would change the build is made, by the developer;
- the developer has seen the planning page and said yes to it;
- the issue holds the goal, the scope and the checks for done;
- no code is written and no file in the repo records the plan.

This skill writes nothing into the repo. `/core-skills:build` builds, and `/core-skills:pr` writes
the decisions into the PR body.

## Where each part of a plan lives

A plan file in the repo is a copy that drifts from the code, and its readers are other skills, not
people. Each part of the plan goes where its reader already looks:

| Part | Home | Its reader |
|---|---|---|
| Goal, scope, checks for done | the issue | the developer, the builder, the reviewer |
| How the solution works, the screens, the open decisions | the planning page | the developer, once, before the build |
| Each decision made, with the option that lost | the planning page, then `## Decisions` in the PR body | the reviewer |
| A ruling that must hold after the PR merges | the issue or the epic, as a comment that names who ruled | every later session |
| A class of failure the project will not guard against | `.claude/project-context.md` › Accepted failures, on the owner's word only | every skill |

A planning page can be private to the person who made it. So nothing lives only on the page:
everything a reviewer or a later session needs is also in the issue or the PR body.

## Read before you ask

The questions are only as sharp as the reading behind them. Read in proportion to the change: a
scan for a small one, a trace through every layer for a feature.

- **Read the integration branch, not a stale checkout.** Fetch first. When the checkout is behind,
  read from the remote branch. A fact read from an old tree is a wrong fact given to the developer.
- **The issue and its epic**, when the project has a tracker (`issue_tracker_skill` in
  `.claude/project-context.md`; `none` means there is no tracker). A decision already written
  there is confirmed, not asked again, and checked against the code first: it can be older than
  the change that overturned it. Search the board for an issue or epic that already covers the
  idea. An issue key is not its database id: resolve the key through the tracker.
- **Whether the defect or gap is still there.** An issue can be fixed, or its file deleted, after
  it was filed. Look at the history of the files it names, or reproduce it.
- **The closest existing feature.** Trace it through every layer it touches. It is the blueprint
  each question is framed against: "comments do X; the same here, or different?" When there is
  none, say so. A first of its kind sets the pattern that later work copies, so it earns more
  questions, not fewer.
- **What can be reused.** Open the shared folders and look; do not go by memory. Present the list
  in the first round.
- **The rules a gate enforces.** Read the architecture tests, the layer rules and the lint config
  themselves, because summaries age. A shape that a gate rejects comes back during the build as a
  design call. For each new class or module, check that its layer may depend on what it needs.
- **The project's own notes**, when `.claude/project-context.md` names them: `references.hazards`
  (defect shapes that reached review here before, each with the seam that ends it) and Review ›
  Accepted failures. A hazard row that matches the change becomes a question in the first round,
  with its seam as the recommended option.
- **`CONTEXT.md` at the repo root**, when it exists. It is the glossary. A term that conflicts with
  it is resolved the moment it comes up, and a new term is added to it.

Design from the codebase, not from first principles. One plan proposed string enums and a new
permission service where the code used int-backed enums and its own class shape, and it was
restarted from zero when a reviewer saw it.

When the developer says something about the code that you doubt, check it before you continue.
"You said X, but `file:31` does Y" is worth more than agreement.

## Ask

Ask only what would change the build. The code answers most questions: confirm those in one click
("the list loads through the store in `useOrders.ts:88`; the same here?") and do not ask them
open.

Three rules, each with its reason:

1. **Every question goes through `AskUserQuestion`.** The developer answers with a click and does
   not have to parse a paragraph. Up to four related questions in one call.
2. **Every question has a recommended option, first, with the reason in its description.** The
   developer reacts to a position and does not have to answer from nothing. Recommend, never
   foreclose: "I would pick X because Y", not "we use X, right?". When an option is wider than the
   request, recommend the literal ask and offer the extra without a recommendation.
3. **Every option is grounded in the code**, with a `file:line` or a named pattern. Ground what the
   option *assumes*, not only what it proposes:
   - that the surface, file, route or state it names exists;
   - that "A covers B, so drop B" holds in every state that produces A or B, not on the happy path
     only;
   - that this repo owns the text it would change;
   - what it costs. Before you offer an option that adds a read or a write path, trace one real
     site: where it sits relative to the transaction, who else writes those rows, what a call
     costs on the busiest path.

   A wrong premise found before the question costs a reworded option. Found after the developer
   said yes, it costs a second decision and a wrong build.

Settle things in dependency order, because a late change to the data shape undoes decisions made
before it: the data and who owns it, then behaviour and permissions, then the screens, then edge
cases, then scope.

- **First round: show what you found.** The feature you would mirror, the pieces you would reuse,
  the layout you would follow. It catches "we already have that" early.
- **For every new request, response or write path, settle three failures:** a response that
  arrives after a newer one, a response whose shape is not checked, and the state after a partial
  failure. In one audit of 216 pull requests, about 130 of 210 review findings fell in these
  three. An Accepted failures ruling can put one out of scope.
- **A tool for developers starts from one example.** State what the script or check does on one
  concrete case, and ask whether that is what the developer wants, before any question about how.
- **Push back on a vague answer** with a concrete story: "user A has X open with unsaved rows,
  user B archives X: what happens to A's save?"
- **Between rounds, restate in two or three lines** what is agreed and what is open.
- **Scope names at least one thing that is out.**

Stop asking when you know what the user will see, what data is involved and where it lives, what
is in and out, how each edge case ends, and which existing pattern each part follows. Do not add
rounds for their own sake.

## Check what you cite

A plan once went through three review rounds for claims that were confident and wrong: a folder
that did not exist, a route that was never defined, a framework retry that did not cover the error
it was said to cover, and a third caller of an endpoint the plan deleted. Each was a short lookup.

Before a path or a symbol goes onto the planning page or into the issue, resolve it:

```bash
printf '%s\n' 'app/Helpers/Slug.php' 'CreateWidgetAction' | bash <this skill's folder>/scripts/verify-citations.sh
```

The script resolves paths against the repo root and the usual source folders, greps bare symbols,
and reports every citation in one pass. A `MISSING` line is a claim to fix or drop. A repo with
another layout sets `CITATION_PATH_PREFIXES` and `CITATION_SEARCH_ROOTS` (see the script's header).
When this skill's folder is not shown to you, it is the newest
`~/.claude/plugins/cache/*/core-skills/*/skills/plan-feature`.

The script answers "does this exist". Three kinds of claim need a look by hand:

| Claim | Check |
|---|---|
| "The framework does X", "the SDK does Y" | Cite the vendor file and line that proves it, or write "check during the build". Do not assert it from memory. |
| A symbol the change removes or renames | Grep every source tree and read every hit. The third caller is somewhere unexpected. |
| A rule the change adds to every sibling (a header on every response, an event on every transition) | Grep the whole family of siblings and list every hit as applied or skipped with its reason. Review keeps finding site N+1 of an N-site sweep. |

Write what you could not check as "check during the build". A reviewer catches a confident wrong
claim more often than a hedged one, so a hedge that hides a decision you owe is worse than asking.

## Two lenses, when they apply

- **A new module.** Read [`references/module-shape-lens.md`](references/module-shape-lens.md) when
  the change adds a service, a client or another module with its own interface. Its test is about
  the interface, not about how much code sits inside. A module that fails it is folded into its
  caller or turned into primitives now: nothing later checks a module's depth before it is built.
- **Security and cost.** Read [`references/surface-questions.md`](references/surface-questions.md)
  when the change touches untrusted input to an LLM, an external call, an endpoint, an audit
  log, a state machine, a new convention, or state in the client. Answer the rows that apply. A
  row that does not apply is left out, with no "N/A" line. The answers go on the planning page
  under What can go wrong, and the risks that remain go into the PR body under Risk and revert.

## The planning page

One page, written for the developer, not for a tool. Short sentences. A picture wherever a picture
is faster than a paragraph: the screen, the path of the data, a before and an after.

| Part | What it holds |
|---|---|
| What we build | One sentence, then one picture: the screen, or the path of the data. |
| Before and after | The same picture twice, with what changes marked. |
| Decisions | Each open decision with its options, your pick and one line of reason. A settled decision keeps the option that lost. |
| What we reuse | The existing feature this one copies, and the shared pieces, by file name. |
| Not in scope | A short list. |
| What can go wrong | Only the risks this change has. |
| Done when | The checks a reviewer can run. A check names what is observed, not a goal. |

How to make it:

- When the session can publish a page (an artifact tool), publish it private to the developer and
  give the link.
- Otherwise write one self-contained HTML file outside the tracked tree, in a folder that git
  ignores, and give its path. Confirm with `git check-ignore` before you write. The page is never
  committed.
- When a decision changes, update the same page. Do not start a second one.

Show the page and ask for a yes. A correction goes back into the questions, then into the page.

## The issue

When the project has a tracker, the issue carries what outlives the page:

- No issue yet: create one in the tracker's own template, through the tracker skill.
- Write the goal, what is in and out of scope, and the Done-when checks into it. When
  `references.site_docs_sync` is set, a change that needs a docs page names that page in a check.
- A ruling that must hold after the PR merges goes into a comment, with the name of who ruled.
  Record only what was decided. A decision the developer did not make is not written as theirs.

Without a tracker, the PR body carries all of it.

## The last question

One `AskUserQuestion` call, after the yes on the page:

- **Build now**: run `/core-skills:build`. It reads this conversation's agreement and the issue.
- **Stop here**: stop. The issue and the page hold the plan, and a later `/core-skills:build`
  starts from them.
- **Split it**, offered only when the change is more than one reviewer can hold in one PR: one
  issue per PR in an epic, with the order as blockers and the shared rulings in the epic's text.
  Nothing is built.

Never end with an open decision handed to the builder. An open decision goes back to the questions.
