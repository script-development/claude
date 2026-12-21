# Core Skills

## Goal

A plugin bundling project-agnostic catalog skills, installed via this repo's marketplace
instead of copied by hand. Each skill's body is identical for every installer; anything
project-specific it needs is read at runtime from one file the consuming project owns:
`.claude/project-context.md`.

## `.claude/project-context.md`

One file per project, holding every fact any installed skill from this plugin needs — not
one file per skill. A missing file, or a missing field within it, means "use the generic
default" — a skill never fails just because the project hasn't set this up.

A starter template ships with this plugin at
[`references/project-context-template.md`](references/project-context-template.md). Run
[`/core-skills:install`](skills/install/) to create the file from it: it keeps only the fields
the skills installed in this project read, detects values from the repo, and asks
(AskUserQuestion) only for what it can't detect. It's additive, so re-run it after installing
another plugin from this marketplace (e.g. `kendo-pm`) to add that plugin's fields without
touching the ones already set. The file it writes holds only values and links to the template,
which stays the one place each field is documented: every skill reads the whole file, so
copied-in documentation would cost context on every read. Copying the template by hand still
works.

**One install skill, not one per plugin.** Every plugin from this marketplace reads the same file,
and its one template lives here; `kendo-pm` declares `core-skills` as a dependency, so this skill
is always present wherever `kendo-pm` is. The template's per-field `used by:` lists already say
which skills read each field, which is all `install` needs to scope the file to what's installed.

**Notation.** A skill below names the fields it reads inline, in backticks (e.g.
`integration_branch`) — that always means "read this field from `.claude/project-context.md`";
the skill states its own fallback for when the field, or the file itself, is absent. A code
block placeholder in hyphenated form (e.g. `<integration-branch>`) stands for that resolved
value, not the field's literal name. This paragraph is the one place that mechanism is
explained — an individual skill only needs to say *which* fields it reads and *what* it falls
back to, not re-explain the degrade-not-fail contract itself.

**Project reference files.** A project's own notes that a skill reads beside its shipped text —
hazards, a docs-sync map, filled-in issue examples, agent-ready calibration, shepard's repo
notes, the browser reference `pr` logs in with — live in the repo and are named under the one `references:` map in that file (e.g.
`references.hazards`). The plugin install directory is shared and replaced on every update, so
nothing a project writes there survives. Each key's reader and default are documented on the key
in the template. The browser reference has a template of its own, shipped at
[`references/browser-reference-template.md`](references/browser-reference-template.md).

**PR screenshots.** `pr` and `shepard` look at each changed screen and keep the PR body's
`## Screenshots` current, one before/after image per screen, following
[`references/pr-screenshots.md`](references/pr-screenshots.md). What that costs is a per-person
choice, so it is set in Claude Code settings, not in the committed project file:

```json
{ "env": { "CORE_SKILLS_PR_SCREENSHOTS": "ask" } }
```

`live` (the default) takes missing screens at once, `ask` asks first, `collect-only` uses only
screenshots dropped in by hand, and `off` takes none. `.claude/settings.local.json` overrides
`~/.claude/settings.json`.

**Accepted failures.** A project's ruling on which failures it will not guard against lives in
the file itself, under `## Review › ### Accepted failures`, not in a reference file: plan-feature, build,
fix-bug, shepard and kendo-pm's triage-reports all read it, and a ruling kept in `CLAUDE.md`
instead is invisible to the session that answers a review finding. `install` moves an existing
ruling there, or walks the template's catalogue of failure classes to write one.

## Where a plan and its decisions live

No skill in this plugin writes a plan, a decisions file, a task list, an implementation log or a
bug file into the repo. A plan file is a copy that drifts from the code, and its readers were
other skills, not people. Each part goes where its reader already looks:

| Part | Home |
|---|---|
| Goal, scope, checks for done | the issue |
| How the solution works, the screens, the open decisions | the planning page `plan-feature` makes for the developer |
| Each decision made, with the option that lost | `## Decisions` in the PR body |
| How the change was proven | `## How it was tested` in the PR body |
| What could break, and how to take it back | `## Risk and revert` in the PR body |
| A ruling that must hold after the merge | the issue or the epic |
| A bug's root cause | a comment on the issue |

A project that still holds `docs/plans/` or `docs/bugs/` folders from earlier versions keeps or
deletes them as it likes: nothing reads them.

## Rules that may never break

A sentence in a skill is a preference the model weighs. A rule that may never break is held by the
git host, CI, a deny rule or a hook. [`references/hard-rules.md`](references/hard-rules.md) lists
those rules and says how a project holds each one.

## MCP servers

This plugin bundles no MCP server and requires none. Skills use these when the session has them,
and work without them:

| Server | Used by | Without it |
|--------|---------|------------|
| Playwright (`playwright@claude-plugins-official`) | `pr` and `shepard` (screenshots of changed screens), `fix-bug` and `build` (looking at a UI change before calling it done) | `pr` and `shepard` say why the PR has no screenshots; `fix-bug` and `build` fall back to another browser-driving skill or your own look |
| The issue tracker's MCP, reached through the skill `issue_tracker_skill` names in `.claude/project-context.md` (default `kendo-mcp`, served by Kendo's MCP server) | `plan-feature`, `build`, `pr`, `fix-bug`, `worktree`, `install` | Set the field to `none` to skip tracker steps; see the [template](references/project-context-template.md) |

Playwright is deliberately not a `dependencies` entry in `plugin.json`. A plugin dependency
can't be marked optional, so declaring it would install a browser MCP in every project,
backend-only ones included. And because Playwright comes from another marketplace, a project
that isn't allowlisted would fail to load this plugin at all. Install it yourself where it
helps: `claude plugin install playwright@claude-plugins-official`.

## Skills

| Skill | Description |
|-------|-------------|
| [install](skills/install/) | Create or top up `.claude/project-context.md` for the plugins installed here: detect values, confirm via AskUserQuestion, never overwrite; re-run after adding a plugin |
| [plan-feature](skills/plan-feature/) | Plan a change with the developer before any code: read the code, ask only what changes the build, make one planning page, end with build or stop. Writes nothing into the repo |
| [build](skills/build/) | Build an agreed change: a branch of its own, the failing test first, a real run, the narrow checks, then the PR through `pr` |
| [pr](skills/pr/) | Open or refresh the pull request: Summary, Decisions, How it was tested, Risk and revert, before/after screenshots of changed screens, and feedback on the linked issue |
| [shepard](skills/shepard/) | Drive one PR to green and answered: fix red CI, give every review finding a disposition, reply before each push, keep a live watch; reads the repo's own notes via `references.shepard_notes` |
| [fix-bug](skills/fix-bug/) | Fix a bug: reproduce it first, propose the fix, write the failing test, fix, and put the proof in the PR |
| [worktree](skills/worktree/) | Start work on a branch: a fresh git worktree or a plain branch off the integration branch, env files, project house rules |
| [sync-worktrees](skills/sync-worktrees/) | Sync every secondary git worktree with the primary: env files, dependencies, optional fast-forward |

The plugin ships no agents. A skill says when a fresh agent is worth its cost; none is required.

## References

Read on demand, never loaded with every session:

| Reference | What it holds |
|---|---|
| [review/](references/review/) | The defect shapes this team met in real reviews. Any review can hold a diff against it |
| [hard-rules.md](references/hard-rules.md) | The rules that may never break, and how a project holds them |
| [pr-screenshots.md](references/pr-screenshots.md) | Looking at changed screens and keeping a PR's Screenshots current |
| [browser-reference-template.md](references/browser-reference-template.md) | Template for a project's own browser reference |
| [project-context-template.md](references/project-context-template.md) | Every field of `.claude/project-context.md` |

## Design record

`docs/plans/plugin-skills-rework/` in the [catalog repo](https://github.com/script-development/claude)
holds the older decisions behind this plugin: why `.claude/project-context.md` exists and why the
skills are bundled into one plugin. Later decisions are in the pull requests that made them.
