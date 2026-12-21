---
name: install
description: |
  Create or top up this project's `.claude/project-context.md` — the one file every installed
  plugin skill (core-skills, kendo-pm, ...) reads for project-specific facts — from the shipped
  template, keeping only the fields the skills actually installed here read. Detects values from
  the repo first and asks (AskUserQuestion) only for what it can't detect or wants confirmed.
  Additive and safe to re-run: never overwrites a value already set. Use whenever the user says
  "install", "set up project context", "configure the plugin", "create project-context.md",
  "init core-skills", just installed a plugin from this marketplace, or added another one (e.g.
  kendo-pm after core-skills) and wants its fields added. Also offer it when another skill
  reports that `.claude/project-context.md` or a field it reads is missing.
---

# Install — set up `.claude/project-context.md`

One file per project serves every plugin from this marketplace (see this plugin's README for why
it's one file and not one per plugin). This skill writes that file for the plugins installed
*here and now*, and tops it up when a plugin is added later. It is the only skill that writes the
file wholesale; every other skill only reads it.

Every field in the file is optional — a reading skill falls back to its own default when a field
or the whole file is absent. So the goal is not to fill in every field: it's to record the facts
where this project **differs** from those defaults. Pinning a value that equals the default is
worse than leaving it unset, because the pinned copy stops following the repo when it changes.

## Step 1: Locate the template and the existing file

The canonical template ships with this plugin at `references/project-context-template.md` (this
plugin's root, two levels above this skill's own directory). If this skill's base directory isn't
known, resolve it:

```bash
# Highest cached version wins: sort -V, not the glob's lexical order (0.3.0 > 0.22.0).
tpl=$(for d in "$HOME"/.claude/plugins/cache/*/core-skills/*/references/project-context-template.md; do
  [ -f "$d" ] && printf '%s\n' "$d"
done | sort -V | tail -n 1)
echo "tpl=$tpl"
```

No template found — stop: *"install can't find core-skills' project-context template; reinstall
the plugin."*

Then check whether `.claude/project-context.md` exists at the repo root
(`git rev-parse --show-toplevel`). Exists → **update mode** (Step 5). Absent → **create mode**.

## Step 2: Work out which fields apply

Each template section and field carries a `used by:` / `Used by:` list of skill names in its
comment. A field applies when **at least one** skill it names is available in this session — the
session's own skill list (plugin skills appear namespaced, e.g. `core-skills:worktree`,
`kendo-pm:triage-reports`) is the source of truth, since a disabled plugin's skills don't run
anyway. `~/.claude/plugins/installed_plugins.json` is a cross-check, not the primary signal.

A **checked-in copy** of a reader counts too: a skill at `.claude/skills/<name>/` or
`~/.claude/skills/<name>/`, or an agent at `.claude/agents/<name>.md`, with the same name as a
`used by:` entry. That's the project moving from its own copies to these plugins — `core-skills`
is installed (this skill is running), but a sibling plugin like `kendo-pm` may not be yet, while
the project still runs its own `triage-reports`. The copy itself has its values
baked in and reads nothing, but the plugin version replacing it will. Say in the summary which
fields were kept on a checked-in copy's account, so the user knows they take effect only once
that plugin is installed.

Drop every field, and every `##` body section, none of whose readers is available.

**The project's file holds data, not documentation.** Every skill reads the whole file each time
it needs one field, and the template's comments and explanatory sections are already restated by
the skills that read them. So none of that text is copied: the template stays the one place that
documents each field, and the project's file links to it (Step 5).

## Step 3: Detect values (in parallel)

For each applicable field, find what the reading skill would get *by default* and whether this
repo has a reason to differ. Only a difference is a candidate value.

Work through **every** applicable field in the table below, in order, and settle each on exactly
one outcome, with its evidence:

- **candidate** — a value that differs from the default (asked in Step 4);
- **default fits** — you checked, and the default already matches this repo;
- **no default, nothing found** — asked in Step 4;
- **undetectable** — the check itself couldn't run (no MCP, no `gh`); stays unset.

"Default fits" is a claim like any other: state what you checked (*"all 29 plan folders are
named after their branch"*), not what the default is. No field is skipped silently. Every
applicable field appears in the Step 6 summary under its outcome, so two runs on the same repo
can be compared line by line.

| Field | Detect | Candidate when |
|---|---|---|
| `issue_tracker_skill` | Is `kendo-mcp` available? Kendo's MCP server serves it, so it shows as `<server name>:kendo-mcp`. Any other tracker skill (`*jira*`, `*linear*`, `*github-issues*`)? | `kendo-mcp` absent and another tracker skill present → that skill; no tracker skill at all → ask (`none` vs leave unset) |
| `issue_tracker_project_id` | If Kendo MCP tools are reachable: list projects (`kendo://projects` resource), match on repo name / issue-key prefix from recent branch names (`git branch -a`) | Always a candidate when a match or shortlist exists — there's no default to fall back on |
| `integration_branch` | Run the `worktree` chain: `origin/development`, `origin/develop`, then `git symbolic-ref refs/remotes/origin/HEAD` | Chain result disagrees with where recent PRs actually merge (`gh pr list --state merged -L 20 --json baseRefName`) |
| `references.*` (`hazards`, `site_docs_sync`, `issue_examples`, `agent_ready`, `shepard_notes`, `browser`) | Files the project already keeps for these: `git ls-files '.claude/references/*'`, then the checked-in copies the plugin replaces (a `hazards.md` under an older checked-in planning skill, the Site Documentation Sync table in a checked-in plan template, filled-in examples in a checked-in `kendo-mcp/references/issue-templates.md`, `kendo-mcp/references/agent-ready.md`, a PR driver's `references/repos/<repo-name>.md`, the URLs and seeded accounts in a checked-in browser skill such as `playwright-browser` or `visual-check`) | A file exists → its path. A checked-in copy only → offer to move it to `.claude/references/<name>.md` (the plugin never reads a skill copy's references) and record that path; the move is the user's to confirm. Nothing found → unset; each reading skill falls back to its own default |
| `worktree_dir` | A Docker build context at the repo root (`docker build .`, compose `context: .`), test-runner or IDE globs over the whole tree | The default `.claude/worktrees/` sits inside that context and the project's `.dockerignore` doesn't exclude it. Check the ignore file, not the Dockerfile's `COPY` lines: the whole context is sent to the daemon before any `COPY` runs, and root-anchored patterns like `backend/vendor` don't match a nested worktree's `.claude/worktrees/x/backend/vendor`. A sibling folder named like the project's existing worktrees (`git worktree list`) is the usual candidate. A `.gitignore` entry already covering the default is not a reason to override, and needs no note: `worktree` checks it itself |

**Migrating from checked-in skills.** A project moving from its own `.claude/skills/` and
`.claude/agents/` copies to these plugins already has the answers baked into them — the values
the catalog's `{{PLACEHOLDER}}` tokens were substituted with at adoption (`project_id: 1`, a
reviewer's hardcoded `git diff -- site/ .claude/` trigger). Grep those copies for the field's
concept, and when the reading skill or agent is gone, check git history
(`git log --all -- .claude/agents/<name>.md`, then `git show <sha>:<path>`). A deletion is
evidence too: record in the option's description *that* the project retired the reader and why
(from the commit message), since that may mean "leave unset" is the project's own decision.

A detection that fails (no network, no MCP, no `gh`) isn't an error — the field simply has no
candidate and stays unset unless the user supplies one in Step 4.

## Step 4: Confirm with the user

Ask only about fields that have a candidate, or that have no default and no detectable answer.
Everything else stays unset without a question — say so in the summary instead.

Use AskUserQuestion, up to four fields per call, one question per field:

- **Detected value** → options: `Use <value> (Recommended)`, `Leave unset — <what the default
  is>`. The built-in "Other" covers a custom value.
- **Shortlist** (e.g. several Kendo projects) → one option per candidate (max 3) plus `Leave
  unset`.
- **Nothing detectable, no default** → `Leave unset — <consequence>` plus the most plausible
  guess, if any.

**Playwright output.** When `references.browser` ends up set (detected now or already in the file),
`pr` and `shepard` will drive the Playwright MCP, which writes snapshots, logs and screenshots to
`.playwright-mcp/`. If `git check-ignore -q .playwright-mcp/x.png` fails, add one question to
the same AskUserQuestion call: `Add .playwright-mcp/ to .gitignore (Recommended)`, or `Leave it —
pr ignores it on this machine only, through .git/info/exclude`.

Put the evidence in each option's description (*"PRs #41–#60 all merged into `develop`"*), so the
user is confirming a fact, not guessing. If AskUserQuestion is unavailable (a headless run), take
every `(Recommended)` option and list the choices in the summary for review.

**Prose sections** (`## Review` → Accepted failures; `## Enforced rules`; `## Worktrees` → Setup,
Gates, House rules): these hold only knowledge verified in this project, with its *why*. Don't invent it.
Write each applicable subsection's heading only if it gets confirmed content; an empty subsection
is left out, not stubbed. Offer — once, as a single question — to draft Gates from the project's
own scripts (`package.json` scripts, `composer.json` scripts, `Makefile` targets). If the user
accepts, check that each script exists, then ask a second question whose option carries the
**exact text** to be written as an AskUserQuestion `preview` (the table plus any notes, such as a
watch-mode script that never exits). Write that confirmed text verbatim; a line the user never saw
doesn't go in. A guess recorded here is followed by every skill as if it were verified.

**Accepted failures** is a ruling, not a fact the repo can show, so the user makes every line of
it. Two paths, in this order:

1. **Migrate a ruling the project already has.** Grep the instruction files (`CLAUDE.md`,
   `AGENTS.md`, nested ones included), and any `DECISIONS.md` files the project still holds from
   earlier planning, for a section that names
   failures the project will not guard against: *"does not defend against"*, *"assumes its own
   stack works"*, *"do not add a try/catch"*, *"accepted risk"*. Found → map each of its entries
   onto the template's catalogue classes, keeping the project's own wording and its reasons.
   Then ask one question whose `preview` is the exact section to be written, and whose
   description names the source lines. An entry that says how to answer a reviewer is not
   carried over: shepard owns that. On a yes, write the section and replace the source section with
   one pointer line (*"What this project does not defend against: `.claude/project-context.md`
   § Accepted failures."*), so sessions writing new code still find it. The source file is the
   user's; say in the summary which lines moved.
2. **Otherwise, walk the catalogue.** Ask first whether to set it up at all (`Skip — shepard
   uses its generic bars (Recommended)` when the project has no reviewer history, `Set it up`).
   On yes, ask one multiSelect call over the template's catalogue, the classes split across
   questions of at most four options: *"Which of these does this project NOT defend against?"*.
   Put what the repo shows in each option's description (a `try`/`catch` around the logger, a
   retry on a first-party call, a pending-submit helper), so the user sees what a yes would
   decline. The unchecked classes are candidates for Still guarded: grep for the guard that
   handles each, and name it where the code shows one. Then ask for the owner and date the
   ruling carries, and confirm the whole section as one `preview`. A class the user did not
   check and no guard handles is left off both lists.

**Enforced rules** is a decision too: which rules may never break in this project, and what
holds each one. No rule comes with the plugin, so ask, and do not assume an answer.

1. **Read what the project already holds.** The deny rules and hooks in `.claude/settings.json`,
   the git hooks the project installs, and the branch protection of the integration branch when
   `gh` can read it (`gh api repos/{owner}/{repo}/branches/<branch>/protection`; a 403 or 404
   means you cannot see it, not that there is none).
2. **Ask one multiSelect question** over the template's four questions: *"Which of these may
   never happen in this project?"*. Put what step 1 found in each option's description (*"branch
   protection on `development` already requires a PR"*, *"no guard found"*), so the user sees
   which rules are already held and which would be a sentence only. "None of these" is a valid
   answer, and then the section is not written.
3. **Confirm the section as one `preview`**: each chosen rule with the guard that holds it, or
   "nothing yet". Ask for the owner and the date the decision carries.

This skill records the decision. It sets no branch protection, writes no deny rule and installs
no hook: the template's § Enforced rules says how, and the user does it.

## Step 5: Write

**Create mode** — write `.claude/project-context.md` in this shape, and nothing else:

```markdown
---
# Written by /core-skills:install. Every field is documented in the template:
# <repository>/references/project-context-template.md
# Left at their defaults: issue_tracker_skill, integration_branch
issue_tracker_project_id: 1
worktree_dir: ../kendo-{slug}
---

## Worktrees

### Gates

<the confirmed text, verbatim>
```

- **Header**: `<repository>` is the `repository` URL in this plugin's `.claude-plugin/plugin.json`.
  It's a link the whole team can open. Never write a local cache path: the file is committed, and
  that path is personal and changes with every plugin version.
- **Left at their defaults**: every applicable field that ended unset, in template order. It
  tells a reader which fields exist, and tells a later re-run which fields were already reviewed.
  Omit the line when every applicable field has a value.
- **Fields**: only those with a value, in template order, with no comments. The reason for each
  value is in the Step 6 summary.
- **Body**: only `## Review` and `## Worktrees`, in that order, and those of their `###`
  subsections (Accepted failures; Setup, Gates, House rules) that got confirmed content. No
  guidance text and no explanatory sections. No confirmed prose → no body at all.

**Update mode** — read the existing file first and change it only additively:

- The header lines are install's own. Refresh them: the template link, and the "Left at their
  defaults" list (a field that now has a value leaves the list; a newly applicable one that ends
  unset joins it). A file without that header gets one.
- An applicable field neither in the frontmatter nor in the defaults list → run Steps 3–4 for it.
  A value is inserted in template order, with no comment; an unset one joins the defaults list.
- A field already present, or listed as left at its default, is the user's decision: leave its
  value alone. Run Step 3 for it only if it's unset, and only offer a value, never replace one.
- A file written in the older, commented shape (every field present, most empty, with per-field
  comments and explanatory sections) → leave its comments and sections alone. Treat an empty field
  as listed at its default. Mention in the summary that re-creating the file (delete it, re-run)
  gives the smaller, data-only shape.
- A confirmed `## Review` or `## Worktrees` subsection missing from the body → add it in
  template order. An existing section is never rewritten.
- A field or section in the file that the template doesn't know (renamed, removed, or
  project-invented) → keep it and mention it in the summary. Don't delete.
- In particular `plan_dir`, `plan_root`, `bug_root` and `bug_runtime_review`: no skill reads them
  any more, because no skill reads or writes plan files in the repo. Keep them, and say in the
  summary that the user can delete them.

If the user chose to ignore Playwright output, append `.playwright-mcp/` to the root
`.gitignore` (create it if missing). That one line is the only change this skill makes outside
`.claude/project-context.md`.

Nothing to add → change nothing and say the file is already up to date for the installed
plugins. Don't commit — the file belongs to the project; leave it for the user.

## Step 6: Summarize

```
## .claude/project-context.md — <created | updated | already up to date>

**For:** <installed plugins whose skills read it>
**Set:**   <field>: <value> — <evidence>
**Unset (using defaults):** <field> — <default in a few words> — <what was checked>
**Unset (undetectable):** <field> — <which check couldn't run>
**Skipped (no reader installed):** <section or field>
**Kept for a checked-in copy:** <field> — read once <plugin> replaces `.claude/skills/<name>/`
**Left alone:** <existing fields/sections, including unknown ones>
**Ignored:** `.playwright-mcp/` added to `.gitignore`
**No longer read:** <plan_root, bug_root, bug_runtime_review, plan_dir> — can be deleted by hand
**Plan folders:** <docs/plans/, docs/bugs/> — written by earlier versions; no skill reads or writes them now
**Enforced rules:** <the rules the user chose, each with its guard> — <those with "nothing yet">
**Moved:** <source file:lines> → § Accepted failures, pointer line left behind
**Replaced by plugin:** `.claude/skills/<name>/`, `.claude/agents/<name>.md` — now also shipped as `<plugin>:<name>`

Re-run /core-skills:install after installing another plugin from this marketplace.
```

Omit the **Ignored** line when `.gitignore` wasn't changed, and the **No longer read** and
**Plan folders** lines when the project has none of them. Whether old plan folders stay as history
is the team's call; this skill does not touch them.

Omit the **Enforced rules** line when the user chose none. Name the rules that have no guard
yet, so the user sees what is still a sentence only.

**Replaced by plugin** lists every checked-in skill or agent (the same locations Step 2 scans)
whose name matches a skill or agent an installed plugin now ships. Both copies stay available
side by side, so a project midway through migrating can end up running either one. List them and
say they can be deleted once the plugin version is trusted; don't delete them yourself. A
checked-in copy with no plugin counterpart isn't listed — it's the project's own skill. Omit the
line when nothing matches.

## What this skill never does

- Never overwrites or deletes a value, field, or section already in the file.
- Never writes a prose rule (Accepted failures, Enforced rules, Setup, Gates, House rules) the
  user hasn't confirmed, and never moves a ruling out of an instruction file without the user's yes.
- Never pins a field to a value that equals its own default.
- Never deletes a checked-in skill or agent, even one a plugin now replaces.
- Never changes `.claude/settings.json`, a git hook or the git host's branch protection.
- Never commits.
- Never changes `.gitignore` beyond the one confirmed `.playwright-mcp/` line.
