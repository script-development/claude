---
# Project Context reference — copy to `.claude/project-context.md` in the consuming
# project and fill in the fields that project needs — or run `/core-skills:install`, which
# does both and re-runs additively after another plugin is installed. Every field is
# optional: a plugin skill that needs a fact it can't find here falls back to its own
# generic default rather than failing. Leave out sections whose skills aren't installed.
#
# This file grows as more catalog skills are converted into project-agnostic plugin
# skills — each conversion adds only the fields *that skill* needs, under a section
# named for the concern (not the skill), so unrelated skills can share a section.
# Don't add a field speculatively; add it when a skill is converted that reads it.
# The comments and explanatory sections below are the one place each field is documented.
# core-skills' `install` copies only field values and confirmed Review and Worktrees content into a
# project's file, and links back here. A hand copy may carry the text, so it must make sense
# there too: don't cite catalog plan decisions (D8, D19, ...) or catalog-only paths below —
# say the reason itself instead.
#
# Canonical source: templates/project-context-template.md in the claude-2 catalog. A plugin
# whose skills read this file (e.g. core-skills) ships an identical mirror under its own
# references/ directory, since an installed plugin's consumer never clones this catalog repo.
# The mirror is generated — .githooks/pre-commit copies this file over it automatically
# whenever this file changes. Edit only this copy; never hand-edit a shipped mirror.

# --- Issue tracking (used by: plan-feature, build, pr, fix-bug, worktree) ---
issue_tracker_skill:   # The skill/command that fetches issue details. Defaults to kendo-mcp
                       # (this org's in-house tracker; Kendo's MCP server serves it) when unset. Set to a different skill
                       # name if this project uses a different tracker, or to `none` if it
                       # genuinely has no issue-tracker integration.
issue_tracker_project_id: # This project's id within that tracker (e.g. Kendo's numeric
                       # project_id) — only needed when the resolved tracker scopes calls by
                       # project id. Leave unset if the tracker has no such concept, or if
                       # issue_tracker_skill is `none`. Used by: plan-feature, pr, worktree, and
                       # triage-reports (from the kendo-pm plugin — this field is shared
                       # across plugins, not owned solely by core-skills).

# --- Directories ---
# Single-path overrides for where a skill's own output or artifacts live. Every field here
# shares one contract: a plain path, optionally with a literal {placeholder} substituted (noted
# per field below), read once by the skill(s) named, degrading to that skill's own generic
# default when the field or file is absent — never a hard failure. Add a new field here only
# when a skill hardcodes a directory convention with no override; don't add one speculatively.
worktree_dir:          # e.g. .claude/worktrees/{slug} — override the default worktree
                       # location. {slug} is the branch name with "/" as "-"; a path without
                       # {slug} is used as the parent folder. Needed when repo tooling
                       # sweeps the whole repo root (a docker build context the project's
                       # .dockerignore doesn't exclude it from, a globbing test runner, IDE
                       # indexing). A default already covered by this project's own .gitignore
                       # is not a reason to override: worktree checks that itself.
                       # Used by: worktree.

# --- Review (used by: plan-feature, build, fix-bug, shepard, triage-reports) ---
# No field: the body's Review > Accepted failures section is read by every skill listed (the
# last one from the kendo-pm plugin).

# --- References ---
# Project-owned reference files that plugin skills read beside their own shipped text. One map,
# one contract for every key: a path from the repo root, read by the skill(s) named on that key,
# degrading to the skill's own default when the key is unset or the file is missing — never a
# hard failure. The plugin install directory is shared and replaced on every update, so a
# project's own notes can't live there; they live in the repo and are named here. Add a key
# here, not a new field, the next time a skill needs a project file; don't add one speculatively.
references:
  hazards:             # e.g. .claude/references/hazards.md — defect shapes that reached review
                       # in this repo more than once, each with the seam or gate that ends it.
                       # plan-feature reads it before the first question and at the security and
                       # cost questions; a review holds a diff against it.
                       # Used by: plan-feature, fix-bug.
  site_docs_sync:      # e.g. .claude/references/site-docs-sync.md — this repo's source-change →
                       # docs-page map. A change that needs a docs page names that page in
                       # the issue's checks for done. Used by: plan-feature.
  issue_examples:      # e.g. .claude/references/issue-examples.md — filled-in, stack-specific
                       # examples of the tracker skill's issue templates, read beside them
                       # whenever an issue is written. Used by: kendo-mcp, plan-feature.
  agent_ready:         # e.g. .claude/references/agent-ready.md — this project's own calibration
                       # of the Ready for Agent criteria; replaces the generic criteria kendo-mcp
                       # ships. Used by: triage-reports.
  shepard_notes:       # e.g. .claude/references/shepard-<repo>.md — the repo notes /core-skills:shepard
                       # reads (gates, auto-fixers, board, merge signal), in the shape of its
                       # references/repos/_template.md. Used by: shepard.
  browser:             # e.g. .claude/references/browser.md — how a session opens this project's
                       # running local app: the URL, the login, the seeded accounts per role,
                       # the 2FA code command, and what the local stack cannot show. Local
                       # accounts only. Shaped like this plugin's
                       # references/browser-reference-template.md. Without it, pr takes no
                       # screenshots and says so in the PR body. Used by: pr, shepard, build,
                       # fix-bug.

# --- Worktrees (used by: worktree, sync-worktrees, build, shepard, fix-bug) ---
integration_branch:    # Override when auto-detection (origin/development, origin/develop,
                       # then the remote default branch) would get it wrong for this project.
                       # sync-worktrees auto-detects differently (origin/HEAD, then main, then
                       # master) but reads this field first, same as the others.
                       # If this project's tracker auto-links branches, also document the
                       # issue-key format under House rules below — a truncated or malformed
                       # key silently breaks the auto-link.
---

# Project Context

Structured facts that project-agnostic plugin skills read to adapt to this project's
conventions, instead of having those conventions baked into the skill's prose at adoption
time. A skill reads only the fields it needs; a missing file, or a missing field within it,
means "use the generic fallback" — never a hard failure.

## Issue tracking

- `issue_tracker_skill` names the skill this project ships for talking to its issue
  tracker. Unset defaults to `kendo-mcp` — this org's own in-house tracker, a sensible
  default within it even though there's no universal one across orgs — as long as that
  skill is actually installed in the project; otherwise (or if a different tracker is in
  use) set this field explicitly, or to `none` to opt out of tracker integration entirely.
- `issue_tracker_project_id` is this project's id within that tracker (e.g. Kendo's numeric
  `project_id`), for a skill whose calls need to be scoped to one project on a shared
  tenant. Leave unset if the tracker has no such concept, or if there's no tracker
  integration at all.

## Directories

Every field here is a single-scalar path override with the same degrade-to-default contract —
see the frontmatter comments above for what each one overrides and which skill(s) read it. This
section exists so that repetition doesn't accumulate one thin subsection per skill; add a line
here, not a new `##` heading, the next time a skill hardcodes a directory convention.

- `worktree_dir` — where a cut worktree lives; see Worktrees below for the richer,
  worktree-specific knowledge this field's own section still carries.

## Review

### Accepted failures

Used by: plan-feature, build, fix-bug, shepard, and kendo-pm's triage-reports. The failures this project
has decided not to guard against, and
the neighbouring ones it still guards. A reviewer that reports every failure case it can construct
files these one PR at a time, and each guard added to close one is new code the next round
reviews. This section is the standing answer: shepard declines a finding whose only producer is
listed as not defended, instead of re-deciding it per finding; triage dismisses a report that asks
for such a guard, and flags an older issue that still does; a plan or a review stops asking for
that guard in the first place. How a reply
closes a reviewer's thread is not written here; shepard owns that for every project.

Write only a ruling the project's owner actually made, with the date or issue that records it. A
ruling written here is followed as if it were verified. Two lists, each entry one failure class
from the catalogue below, in the project's own words:

- **Not defended** — the producer, the reason, and what happens instead (*"our own database
  down: an outage is an incident, monitoring reports it"*). Name it so a finding can be matched
  against it: the component, not a feeling.
- **Still guarded** — the classes that do happen on a working system, each with the guard that
  handles it (*"a double submit: the pending guard on every form"*). Without this half, the first
  list reads as permission to drop guards that are needed.

A class on neither list gets shepard's generic bars. If sessions writing new code must follow the
ruling too, the project's own instruction file (`CLAUDE.md`, `AGENTS.md`) points here; it does not
keep a second copy.

**The catalogue.** The classes `/core-skills:install` asks about, so every project answers the same
questions. Each is a *producer* of a failure, not a place in the code:

| Class | The failure it produces |
|---|---|
| Own infrastructure | The project's own database, cache, queue, log channel, websocket server or notification dispatch fails |
| Own backend answering badly | A first-party endpoint returns an empty body, the wrong shape, or a 5xx |
| A guard failing | The logger, error reporter or toast that handles a failure itself throws |
| Session ending under a page | Logout or expiry while a mounted page still holds state or has a request in flight |
| A re-fired request | The same user re-issues a read (typing, a filter, a pager) before the previous answer lands |
| A double submit | The same write is sent twice before the first answer lands |
| Concurrent writers | Two writers change the same rows at once |
| Third parties | An external service the project does not run fails or answers badly (payments, AI, storage, mail, a code host) |
| User errors | Validation, permission, a row someone else deleted, a conflict |
| A deploy mid-session | A stale frontend build, or cached data from an older release |

```
### Accepted failures

Ruled by <owner>, <date> (<issue>).

**Not defended**
- <class>: <reason>; <what happens instead>.

**Still guarded**
- <class>: <guard>.
```

## Enforced rules

Used by: build, pr, shepard, fix-bug, worktree. The rules this project has decided may never
break, and what holds each one. Which rules those are is the project's own decision: no plugin
skill brings one along, and an empty section means the project enforces none.

The section exists because a sentence in a skill, or in this file, is a preference: the model
weighs it against everything else it reads. A rule the project wants held without exception is
held by something that does not weigh. The guards, strongest first:

| Guard | What it holds | Its limit |
|---|---|---|
| Branch protection on the git host | No push to a protected branch without a PR and green CI, no force-push to it | Covers the protected branches only. It also covers people |
| CI | A check that fails the PR whatever happened on the developer's machine, a skipped git hook included | Runs after the push |
| A deny rule in `.claude/settings.json` | A command a session may not run, such as `Bash(git push --force *)` | It matches the command as written, so another spelling of the same command passes. It stops the plain mistake |
| A hook (`PreToolUse`) | A condition a pattern cannot express: the target of a push, a flag at any position, a call that resolves a review thread | A script the project writes, tests and maintains |

A deny rule in the project's settings also binds a developer whose own settings allow the
command, so the team decides it together.

Questions a project usually answers here. Each is a question, not a default:

- May a session push to the integration branch, or only through a PR?
- May a session force-push?
- May a commit or a push skip the git hooks (`--no-verify`)?
- May a session resolve a reviewer's thread?

Write each rule the project decided on, with the guard that holds it and where that guard is set.
A rule that has no guard yet is written with "nothing yet", so a session knows it is a sentence
only. A skill that meets a refusal from one of these guards reports it and does not try another
spelling of the command.

```
## Enforced rules

Decided by <owner>, <date>.

| Rule | Held by |
|---|---|
| <rule> | <guard, and where it is set> |
| <rule> | nothing yet |
```

## References

Every key under `references` shares the one contract in the frontmatter comment: a path from the
repo root, a default when it's unset or missing. What each file holds and who reads it is
documented on its key. Kept here, not in the skills' install directory, because that directory is
shared by every project and replaced on each plugin update; kept as one map, not a field per
skill, so a new file costs one key rather than a new mechanism.

## Worktrees

`integration_branch` is a simple one-line override — see the frontmatter comments above.
`worktree_dir` lives in Directories above, since it's a single-scalar path; it's still
referenced here in House rules, because the knowledge of *why* its default might need overriding
(a build context that sweeps it) is worktree-specific. Everything below `integration_branch` is
richer, project-verified knowledge that doesn't fit a single scalar, so it lives here as prose
instead: only write down what you've actually verified in this project, with the reason it's
true, not what seems like it should be true. A rule without its *why* goes stale silently, and a
skill reading this section follows it anyway.

### Setup

Exact commands, in order, beyond the generic env-file copy and lockfile-based installs a
plugin skill already does on its own. Then the do-nots, each with its cost — this half
matters more than the commands, because the default is to add setup, not leave it out.

```
# example
cp path/to/.env.example path/to/.env
<install command>
```

- **No `<thing>`.** <What it would buy, and why that's nothing here.>

### Gates

The commands that judge whether a change is safe to ship, per side of the codebase, run from
the worktree root:

| Touched | Commands |
|---|---|
| `<side>` | `<command>`, `<command>` |

Call out any script whose base variant hangs (a watch-mode test runner never returns).

### House rules

Anything a session should know once it's working in a worktree for this project: hooks that
block an edit until a skill is loaded, formatters that run on save (and must never be run by
hand), coverage expectations, shared state a worktree mutates that the primary checkout also
sees (a shared database, cache, or tenant — say what's harmless and what breaks another
branch), and the order skills should run in to ship.

Also the place for one narrower note, when it applies: the issue-key format this project's
tracker expects if it auto-links branches (a truncated or malformed key silently breaks the
link).
