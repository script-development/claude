---
name: triage-reports
description: |
  Triage the pending reports (bug reports, feedback, feature requests) in a project's Kendo
  report queue, one by one, with the user. For each report it gathers the evidence, recommends a
  verdict (Promote, Combine or Epic, Park, or Dismiss with a recorded reason), and the user
  decides. It holds each report against the project's product context, its Accepted failures
  ruling and the existing issues, and writes a promoted report as a typed issue on the canonical
  templates. Use it when the user wants to triage, check or process the report queue, or asks
  about pending reports or unprocessed feedback.
---

# Report Triage

Walk through pending Kendo reports one-by-one and decide the right response to each. Promotion is
**one** of four outcomes — not the default gravity. The user makes every call; the model gathers
the evidence and recommends.

Done means: every pending report has a verdict the user gave, every verdict is executed, every
Dismiss has its reason on record, and the user has the summary of Step 6.

A session with no person present executes no verdict, because every verdict is the user's. It
reports the decision cards with its recommendations and stops there.

## Prerequisites

- **The Kendo tools.** This skill names each tool of the Kendo MCP server by its own name, such as
  `list-reports-tool`. The full name starts with a prefix that holds the name the user gave the
  server when they connected it: `mcp__<server name>__list-reports-tool`. A user with several
  tenants has several servers, so pick the one whose tenant holds the project.
- Reads `issue_tracker_project_id` from `.claude/project-context.md` (see this plugin's own
  [README](../../README.md)) for the project to triage. If unset, discover it via `kendo-mcp`'s
  own `kendo://projects` resource and ask the user which project to triage.
- Load the `kendo-mcp` skill, which the Kendo MCP server serves (not this plugin), for MCP resource
  URIs, tool references, and the **canonical issue templates** in its
  `references/issue-templates.md` (the server's `skill://kendo-mcp/references/issue-templates.md`
  resource). That file is the single source of truth for Feature (user story), Bug (cause-known / repro-first), and
  **Task** formats. This skill does **not** carry its own copies — always write promoted issues
  against the canonical templates so they match every other issue in the backlog.
- The **`Ready for Agent`** criteria: the file `references.agent_ready` names in
  `.claude/project-context.md` when set (a project's own calibration wins), else this skill's own
  [`references/agent-ready.md`](references/agent-ready.md). Every Promote verdict is
  scored against them (Step 4.8) and the label is applied at promotion (Step 5). The criteria
  live there, not here.
- A **product-context source** is the fit oracle for the "do we want this?" decision — see
  Step 0. If the repo ships a product-context skill (company docs, positioning, personas) or a
  product docs folder, that is the oracle. If it ships neither, the user is the oracle.
- If your project ships a domain glossary (e.g. `CONTEXT.md`), read it before triaging —
  especially any **Report → Issue** promotion semantics. The semantics are universal across
  consumers: a promoted report becomes a *new* issue with a fresh `PROJ-XXXX` key,
  not a relabel. Use the canonical terms in any issue you promote, and flag a term back to the user
  if their phrasing conflicts.
- Read `docs/triage/decisions.md` for its **Declined patterns** section — reusable "we don't do
  this" rules to match new reports against (Step 1). The path is a repo convention shared by every
  consumer of this skill; keep it so the rules are found in the same place everywhere. Create the
  file on first need with a `# Triage decisions` heading and a `## Declined patterns` list, one
  bullet per rule: the ask, the persona or principle it conflicts with, the date first declined.
- Read `.claude/project-context.md`'s **Review › Accepted failures** section, when it has one:
  the failure classes the project has ruled it will not guard against (**Not defended**) and the
  ones it still guards (**Still guarded**). Step 4.2 matches every report against it, beside the
  Declined patterns. Most guards a project later removes entered through this queue: a reviewer
  files a failure case, triage promotes it, and an agent builds the guard.
- Check `dismiss-report-tool`'s parameters once. When it takes `category` (+ `note`),
  every Dismiss records its reason **on the report itself** and `docs/triage/decisions.md` holds
  only the Declined patterns. A Kendo release without those parameters takes only `report_id`:
  then the reason goes in a `## Dismissal log` table in that file instead (see Step 5, Dismiss).
  Either way a Dismiss is never silent.

## Why This Exists

Reports are raw user signal — bug reports, feature requests, confusion, praise. **Most signal is
not a new issue.** Some describes a real defect (→ issue). Some is a good idea aligned with where
the product is going (→ issue). But plenty is a valid request that isn't planned, a duplicate,
already shipped, or not a real, actionable report at all.

The job of this skill is to decide the *right response* to each one — and to make that decision
defensible against the product's direction, not just convert everything into board clutter. The
old flow was a conversion funnel (Promote / Dismiss / Combine) that biased toward turning every
report into an issue. This flow is a judgment process.

## Verdicts (the four outcomes)

| Verdict | Meaning | Backend action |
|---------|---------|----------------|
| **Promote** | Real signal, we want it, now | `promote-reports-tool` (correctly typed, canonical template) |
| **Combine / Epic** | Duplicate → one issue; thematic cluster (≥3) → epic | `promote-reports-tool` batch, or `create-epic-tool` + promote into it (`epic_id`) |
| **Park** | Not deciding now — leave it alone | **No backend call, no record.** Report stays Pending and resurfaces next run. The deliberate "decide later" bucket (a better mechanism is a future call). |
| **Dismiss (+ reason)** | Not becoming work: not-planned / invalid / duplicate / already-shipped | `dismiss-report-tool` with `category` (+ optional `note`) — **always pass a reason**, recorded on the report |

> **There is no separate "Decline".** A valid-but-unwanted request (not-planned) is just a
> **Dismiss** whose *reason* is "not-planned" — the verdict is the same archive action, the
> nuance lives in the recorded reason. "Not-planned", "invalid", "duplicate" and
> "already-shipped" are reason values, not distinct verdicts.
>
> **Every Dismiss records a reason.** `dismiss-report-tool` takes a `category` (+ optional
> `note`), stored as `dismiss_reason` / `dismiss_reason_note` on the report. On a Kendo release
> whose tool has no `category`, the dismissal log in `docs/triage/decisions.md` holds the reason
> instead (see Prerequisites). A Dismiss is never a silent black hole.

## Step 0: Load product context (the fit oracle)

The oracle for the "do we want this?" decision. Load the repo's product-context source and pull:

- **Target personas / end-user roles** — who the product is for.
- **Positioning** — what the product deliberately is and is not, especially versus the
  alternatives it competes with. Surface area we deliberately don't chase.
- **Product decision principles** — the tie-breakers for product calls.

Where to find it, in order of preference:

1. A **product-context skill** in the repo (e.g. a company-docs or product-docs skill). Invoke it
   and pull only the docs you need.
2. A **product docs folder** (`docs/product/`, a positioning or personas doc). Read the relevant
   file(s).
3. **Neither exists** — ask the user for product fit at the point of decision (Step 4.5). Say
   plainly that the repo has no product-context source, so the fit judgement is theirs, and
   suggest recording the answer as a Declined pattern or a product doc so the next run has an
   oracle.

**Fetch lazily and narrowly.** Only pull the oracle when the queue actually contains a
fit-ambiguous feature, and fetch only the doc(s) you need (e.g. just the auth decision doc for a
security ask) rather than all of positioning + personas + principles every time. A bug-only or
task-only queue needs none of this. When you do fetch, summarise the relevant points in-context
and cite them *by name* in the fit-check.

> Bugs and Tasks largely **bypass** the fit gate: a bug is a defect in something already chosen
> (the question is fix-vs-accept, not fit); a Task is internal (refactor / infra). The fit gate
> fires mainly on **features** and on **"is this something the product does at all?"** asks.

## Step 1: Gather data (parallel)

Fire in one tool-call block:

1. **Pending reports**: `list-reports-tool` with `project_id: <project-id>, status: 0`
   (0=Pending — filtered server-side, so the response is pending-only). The tool returns the
   first 20 reports unless you pass `limit`, and its `truncated` flag says that more wait. Read
   the whole queue before you state a count in Step 2.
2. **Project context**: `prepare-project-context-tool` with `project_id: <project-id>`
   — returns `project`, `lanes` (lane IDs), `sprints` (all Planned/Active), `active_sprint`
   shortcut, `labels` (id + name + color — use `label.id` for the `label_ids` filter in search
   and for `label_ids` at promotion), `members` (assignee lookup), `current_user`.

Also read `docs/triage/decisions.md` and load its **Declined patterns** — the reusable "we don't
do this" rules. You match new pending reports against these in Step 4.

## Step 2: Confirm pending count

Tell the user the count:

> "Found N pending reports. Let me cross-reference with existing issues."

If zero pending reports, say the queue is clean and stop.

> Note: previously-**Parked** reports reappear here with no flag (Park leaves no record by
> design — the resurfacing mechanism is a future call). Dismissed reports are gone from this list.

## Step 3: Cross-reference existing work (one fetch)

Fetch the existing-issue set **once** to match reports against — do not re-query per report. In
parallel:

1. **Active sprint issues**: `search-issues-tool` filtered by active sprint (status=1).
2. **Backlog issues**: `search-issues-tool` filtered by the To Do lane (`lane_id` from
   Step 1).
3. **Recently-resolved work**: for bug reports especially, also check the **Done lane** (`lane_id`
   from Step 1, most-recently-updated) and recent merges — "we already fixed that" is one of the
   most common and highest-value dismiss reasons, and it only surfaces if you look at closed work.

Keep the key fields of each issue: key, title, lane, sprint, type, priority, label_ids. In Step 4
you match each report against this in-context set (no second round-trip per report). You can narrow
either search with `label_ids` (resolved from Step 1's `labels` array) when the user wants to
focus on a specific label. `search-issues-tool` returns 25 issues unless you pass `limit` (100 at
most), and its `truncated` flag says that more matched: a set that was cut misses overlaps.

> **Search caveat:** `search-issues-tool` matches a multi-word query as a **literal phrase**, not as
> separate words, so `"comment submit shortcut"` can return zero even when a match exists. Prefer
> **single-word** queries, or rely on the lane fetches above and match in-context.
>
> Measured against a live Kendo project, on one issue whose title holds both `consumer` and
> `queue`, apart, and the contiguous phrase `report queue`:
>
> | query | hits | what it rules out |
> |-|-|-|
> | `consumer` | several, incl. that issue | nothing — the baseline that proves the issue is findable |
> | `consumer queue` | **0** | a bag-of-words AND. Both words are in that title, not adjacent |
> | `report queue` | **1**, that issue | "multi-word queries never match". This phrase *is* contiguous |
>
> Stricter than AND, not looser, so a multi-word query misses more often than an AND reading
> predicts. There is no documented OR syntax, and a phrase match would search an OR-style string
> verbatim.

Done issues are context only — they tell you a report was already addressed ("shipped in
`PROJ-XXXX`") so you can Dismiss it with that reason. **Never reopen, update, or
append to a Done issue.**

## Step 4: Per-report triage

Go through each pending report one at a time with `AskUserQuestion`. This is the core — the user
makes every decision. The goal of each pass is to fill a small **decision card** — *value, fit,
effort* — and nothing more. Those three inputs point your **recommendation** almost mechanically.
You never decide a verdict yourself — every report is presented in Step 4.8 and the user ratifies
or overrides it. The recommendation logic:

- wanted + cheap → recommend **Promote** now (easy win)
- wanted + expensive → recommend **Park**, or an **epic** / `/core-skills:plan-feature` pass
- not wanted, or already-shipped / invalid → recommend **Dismiss** (with the reason); no need to
  size work you'd advise against
- genuinely unsure / "decide later" → recommend **Park** (leave it Pending)

For each report, in order:

1. **Read it.** What is the user actually *experiencing*? (Not yet: what did they ask for.) The
   list cuts a long description: when `description_truncated` is true, read the whole report
   with `get-report-tool` first.

2. **Ruled out already?** Two sources, both checked before the fit gate:
   - **Declined patterns.** If the report matches a rule in `docs/triage/decisions.md`'s
     **Declined patterns** (e.g. "mobile login without 2FA"), recommend **Dismiss** with that
     reason and a pointer to the pattern — no need to re-run the fit gate.
   - **Accepted failures.** Name the report's *producer*: what has to fail or happen for the user
     to see the problem, not the file the report names. Match it against the section from
     Prerequisites:
     - **Only producer listed under Not defended** → recommend **Dismiss** `not-planned`, even
       when the fix it asks for is one line. The note names the class and its reason in plain
       words ("only our own backend's 5xx can fail this load, and the central error toast already
       reports it"). The project has already ruled on these conditions; re-deciding them per
       report is how the guards it declined came back.
     - **A second producer that is not listed** (a 403 the user can trigger, beside our own 5xx)
       → carry on with the report on that producer alone. When you promote it, write the declined
       half into the issue's Scope › Out with the class name, so the builder does not add that
       guard back.
     - **Producer listed under Still guarded** → never dismissed on the ruling's account. The
       guard the section names is the fix shape the promoted issue cites.

     No section, or no match → carry on to step 3.

3. **Classify** — this is the Bug / Feature / Task differentiation, made explicit. Reports carry
   no type (`source` is only Manual vs Api — provenance, not category), so type is *your*
   judgment:
   - **Not a real product issue?** Support question, user error, docs gap, "how do I…" (answer /
     redirect the user first), or spam / a test submission with nothing to act on → it is not an
     issue. **Dismiss** with reason `invalid`.
   - **Bug** (`type: 1`) — existing behaviour is wrong or broken.
   - **Feature** (`type: 0`) — new user-facing capability.
   - **Task** (`type: 2`) — work with no direct user-facing surface: refactor, infra, perf,
     chore, dependency bump.

4. **Overlap.** Match against the existing-issue set from Step 3 (open *and* recently-resolved)
   and against *other pending reports* (cluster detection — three reports about one theme may be
   an epic, not three issues). An already-shipped match → **Dismiss** with reason `already-shipped`.

5. **Value + fit** (features + ambiguous asks; skip for clear bugs/tasks). Two halves of the
   "do we want this?" question:
   - **Value** — which persona does it serve, and how often do they hit the pain? Reinforce with
     signal count ("3 similar reports this month" is stronger than one).
   - **Fit** — check it against positioning and a decision principle from Step 0. If the repo has
     no product-context source, put the fit question to the user here, in one sentence.
   Form a *recommendation* — promote / park / dismiss — **in product terms**, not "low priority".
   This step is cheap, so form it **before** sizing: if your recommendation is **Dismiss** on fit
   alone (not-planned), skip the sizing pass (Step 4.6) — there's no point estimating work you're
   advising against. You still present it (Step 4.8) and the user makes the call; if they push back
   ("no, I want this"), *then* size it and re-present. Skipping sizing skips Grep calls, never the
   user.

6. **Size the work (effort).** This is what the lightweight investigation is *for* — not to
   understand the feature in the abstract, but to answer "how much work is this, and does the
   codebase already make it cheap?" Run only for promote/park candidates and (lightly) for bugs.
   A few Grep/Glob calls to the relevant area, then pick a band and **state the evidence behind
   it** — a grounded claim the user can check, never a bare number:
   - **Trivial** — extends something that already exists; ~1 file / a few lines
     (e.g. "add a field to the report resource — the column's already there").
   - **Small** — one component or handler + its test; under half a day.
   - **Medium** — a few files across layers (UI + backend + maybe a migration); ~1–2 days.
   - **Large** — new subsystem, multi-layer, or a migration with backfill. Doesn't fit one
     issue → recommend an **epic** or a `/core-skills:plan-feature` pass, not a flat promote.

   *"Small — board already has multi-select via the selection store; add one bulk-action +
   endpoint"* beats *"~4h"*. For **bugs**, sizing is lighter (one-line fix or a rabbit hole?) and
   feeds *priority*, not the keep/drop call.

7. **Need, not solution** (features). Separate the *job-to-be-done* from the reporter's proposed
   fix. People report solutions they imagined ("add a checkbox in settings"); your value-add is
   the underlying need ("I keep losing my filter when I navigate away"). The promoted user
   story's acceptance criteria describe the **outcome the user needs**; the reporter's suggested
   mechanism goes in **Context**, never in AC. (This is the canonical templates' "AC at the
   outcome layer, not mechanism" rule.)

8. **Present via `AskUserQuestion`** — lead with the **decision card** so the user weighs value
   and cost side by side, then the tailored verdicts:

   > **#42 — "Bulk-archive old issues"** · Feature
   > **Value:** team leads with 200+ issues; 3 similar reports this month
   > **Fit:** serves the team-lead persona; aligns with the "fast, keyboard-first" principle ✓
   > **Effort:** **Small** — board already has multi-select (the selection store); add one
   > bulk-action + endpoint (~2 files + test)
   > **Overlap:** none open or shipped
   > **Agent:** ready — precedent: the selection store's existing bulk-action; no siblings in flight
   > → Recommended: **Promote**, Medium

   - Recommendation **first**, marked "Recommended".
   - **Agent line on every Promote/Combine card**, scored against the `Ready for Agent` criteria
     (Prerequisites): `ready` plus the brief hints (in-tree precedent, blockers, coupled
     siblings), or `not ready — <the failing criterion>`. When the only failing criterion is
     **one open product decision**, put that decision to the user on the same card (as a verdict
     variant or a second question) — a ruling now is what turns the issue ready, and it goes into
     the issue body, not the label. Large effort is never labelled: recommend the epic split
     instead.
   - **2–4 verdicts tailored to this report** (AskUserQuestion caps at 4 options + auto-"Other").
     Don't show verdicts that don't apply — e.g. *Combine* only when there is an overlap
     candidate; *Park* when it's genuinely a "decide later"; *Dismiss* (always state the reason)
     for not-planned / invalid / duplicate / already-shipped.
   - When the user picks **Promote**, the effort band can seed `estimated_minutes` if they want it.
   - If sizing was skipped (a Dismiss-on-fit recommendation), the **Effort** line reads
     *"not sized — recommending Dismiss (not-planned)"*. If the user overrides toward
     Promote/Park, size it then and re-present the card.
   - A Dismiss on the project's Accepted failures skips sizing the same way. Its card carries a
     **Ruling:** line in place of **Fit:**, naming the producer and the class (*"only our own 5xx
     fails this load — Not defended: own backend answering badly"*).
   - Every **Dismiss** option must carry a one-line reason — that reason is what gets recorded.

### Handling user input

The user may:
- Pick a verdict directly — proceed.
- Pick with notes — fold their context into the next step (issue body, or dismiss reason).
- Reject all options — re-ask with adjusted verdicts based on their feedback.
- Give design direction (e.g. "opt-in checkbox, localStorage") — capture it in the promoted
  issue's **Context**, keeping AC at the outcome layer.
- Correct your understanding ("you got this wrong") — investigate further (use an Explore agent
  for the relevant codebase area) before re-presenting.
- Ask to assign someone — use `members` from Step 1 to resolve the user ID.

### Investigation depth

The sizing pass (Step 4.6) is an **estimate, not a spec**. A few Grep/Glob calls to confirm
whether the hook already exists and gauge how many layers it touches — then pick a band and move
on. The point is a verdict, not a plan; precision is what `/core-skills:plan-feature` is for *after* the
report is promoted. Go deeper (an Explore agent) only when the user asks, or when the estimate
straddles a band boundary that changes the verdict (e.g. "Small → just promote" vs "Large → epic").

## Step 5: Execute verdicts

Collect every verdict during Step 4, then execute in batch at the end (parallel where possible).

### Promote / Combine

Use `promote-reports-tool`. Write the issue against the **canonical templates** in the
served `kendo-mcp` skill's `references/issue-templates.md` —
Feature (user story), Bug (cause-known or repro-first), or **Task** (direct description). Do not
inline or improvise a template.

Triage-specific deltas to apply on top of the templates:

- **Type** — set `type` to the class you decided in Step 4.3 (`0` Feature / `1` Bug / `2` Task).
- **Priority** — full 0–4 scale, not a 3-bucket guess:
  - `0` Highest — security, data loss, outage, broken core flow with no workaround
  - `1` High — blocks a core flow (has a workaround)
  - `2` Medium (default) — functional bug or meaningful UX gain
  - `3` Low — minor UX, small polish
  - `4` Lowest — cosmetic, icebox
- **Use the fuller field set** the tool supports (the old flow ignored these):
  - `epic_id` — promote a clustered theme *into* an epic instead of a flat issue.
  - `estimated_minutes` — when the user gives a rough size.
  - `blocked_by_ids` / `blocks_ids` — when the report depends on or unblocks known issues.
- **Accepted failures** — before the call, read the acceptance criteria you wrote and name what
  each one defends against. An AC that asks for a guard whose only producer is listed under
  **Not defended** (a retry or an error state for the project's own backend failing) comes out
  of the acceptance criteria and goes into Scope › Out with the class name. The builder builds
  what the acceptance criteria ask, and nothing after triage holds the issue against the ruling.
  Skip this when the project has no such section.
- **Labels**: pass `label_ids` in the `promote-reports-tool` call, with the label IDs resolved
  from `labels` in the Step 1 project-context response. On a Kendo release whose tool takes no
  `label_ids`, call `sync-issue-labels-tool` right after the promotion with the new issue's `id`.
  Two cases:
  - **`Ready for Agent`** — applied to every promoted issue whose card scored `ready`
    (Step 4.8), resolved by name from the `labels` array. The user ratified the score with the
    verdict, so no second confirmation. If the label is missing from the project, say so and
    skip it; do not create labels from triage.
  - **`Needs Decision`** — applied instead when the card scored `not ready` on the open
    product decision alone and the user chose not to rule on the fork during triage. The ruling
    later flips the label. Same by-name resolution, same skip when it's missing.
  - Any other label only when the user explicitly asks for it.
  `sync-issue-labels-tool` replaces the whole set, so pass it every label the issue should carry
  in one call.
- **Combine**: pass multiple `report_ids` in one call — every report in the batch is promoted to
  the one new issue, none is dismissed. For a thematic cluster, prefer `create-epic-tool` then promote
  each into it via `epic_id`.
- **Standard params**: `project_id: <project-id>`, `lane_id`: the To Do lane id from Step 1;
  `assignee_id` only if the user said who; `sprint_id` only if the user said to add it. If the
  user names a sprint (e.g. "put it in Sprint 12"), the `sprints` array in the Step 1
  `prepare-project-context-tool` response already covers Planned/Active sprints; call
  `get-sprints-tool` with `project_id: <project-id>` only when the named sprint is
  not in that list.

Fold any design decision the user made during triage into the issue **Context** (not AC).

### Dismiss (always with a reason)

Run `dismiss-report-tool` with the `report_id`, `category` (`not-planned` /
`invalid` / `duplicate` / `already-shipped`), and an optional `note` — the reason is recorded
directly on the report as `dismiss_reason` / `dismiss_reason_note`. No ledger entry to write.

**Settle the category and note before the call.** Kendo refuses to dismiss a report a second
time ("This report has already been dismissed."), and the MCP server has no tool that edits a
report, so a second call cannot correct either.

On a Kendo release whose tool takes only `report_id` (Prerequisites), dismiss with that, **then
record the reason** in `docs/triage/decisions.md`: a row in its `## Dismissal log` table (add the
section above Declined patterns if it is missing), newest on top:

```markdown
| Report ID | Title | Reason | Note | Dismissed |
|-----------|-------|--------|------|-----------|
| 42 | "add velocity charts" | not-planned | Matches the metrics-dashboards declined pattern. | 2026-01-01 · <decider> |
```

Once the tenant's release accepts `category`, stop adding rows; the report is the record.

If the report is an instance of a recurring ask (especially from external users), also add or
update a rule in `docs/triage/decisions.md`'s **Declined patterns** section so future matches can be dismissed on sight.

No confirmation needed — the user already confirmed the verdict via AskUserQuestion.

### Park

**No MCP call, no record.** The report stays Pending and will resurface next run. Park is the
deliberate "decide later" bucket — don't write a ledger row for it (a real resurfacing mechanism
is a future call).

## Step 6: Summary

After all reports are processed, show:

```markdown
### Promoted (N)
| Issue | Report | Type | Priority | Agent | Assignee |
|-------|--------|------|----------|-------|----------|
| PROJ-XXXX | #XX | Feature/Bug/Task | Highest…Lowest | ready / — (criterion) | name or — |

### Parked (N) — left Pending, no record
| Report | Why deferred |
|--------|--------------|
| #XX | … |

### Dismissed (N) — reason recorded on the report
| Report | Reason | Note |
|--------|--------|------|
| #XX | not-planned / already-shipped / … | … |
```

If any reports were dismissed, remind the user where each reason was recorded — on the report, or
in the dismissal log on a release without `category` — and mention any new Declined pattern added
to `docs/triage/decisions.md`.

## Edge cases

- **Large queue (>30 pending)**: ask whether to process all, or focus on a date range / reporter.
- **Reports with attachments**: mention the count — the user may want to view them
  (`fetch-attachment-tool`) before deciding.
- **Vague / terse reports**: present as-is; don't auto-dismiss for lack of detail — the user often
  knows what a terse report means.
- **Recurring dismiss pattern**: if several reports request the same not-planned thing, capture it
  once as a **Declined pattern** in `docs/triage/decisions.md` so the next instance is a
  one-glance Dismiss.
- **Thematic cluster**: ≥3 reports on one theme → offer an epic (`create-epic-tool` + `epic_id`) rather
  than N separate issues or a lossy Combine.
- **User provides context not in the report**: fold their knowledge into the promoted issue.
- **Multi-project consumers**: default to `<project-id>` (`issue_tracker_project_id`) but respect
  any project the user names.
