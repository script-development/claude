# Claude Code Skills Repository

The skills this team loads in its projects. Most ship as plugins; a few are copied by hand.

## Repository Structure

- `plugins/<plugin>/skills/<name>/SKILL.md` - The skills the team installs. This is the only copy
  of each: there is no second copy elsewhere in this repo.
- `plugins/<plugin>/references/` - Files several skills of a plugin read on demand.
- `skills/<name>/SKILL.md` - Skills that no plugin ships. A project copies one by hand and adapts
  it, so a consumer's copy may differ.
- `.claude/agents/librarian.md` - This repo's own upkeep agent. There is no shared `agents/` folder:
  a skill says when a fresh agent is worth it, and none is required.
- `templates/` - Templates for a new skill or agent. Three files there are canonical sources that
  core-skills ships as a mirror in `plugins/core-skills/references/`: see each file's own header
  comment.
- `docs/` - Contributing guide and best practices. `docs/plans/` is history: no new plan docs are
  written there.
- `.githooks/` - Optional shared git hooks. One-time setup per clone:
  `git config core.hooksPath .githooks`. Currently: `pre-commit` keeps
  `plugins/core-skills/references/project-context-template.md`,
  `browser-reference-template.md` and `pr-screenshots.md` in sync with their canonical sources in
  `templates/` whenever a source changes.
- `.github/` - CI: shellcheck over every `*.sh` under `plugins/`, and every `*.test.sh` suite, found
  by name.

## When working in this repo

- **Before you add structure to a skill** (a step, a role, a rule, a check), read
  `docs/best-practices.md`. Structure built for a weaker model costs tokens and blocks a current
  model's judgement.
- **A rule that may never break** goes into a hook, a deny rule or CI, not into a sentence in a
  skill. Which rules those are is each project's decision, recorded in its
  `.claude/project-context.md` § Enforced rules. No plugin skill brings one along.
- **A script gets a test beside it** as `<name>.test.sh`. CI finds it without an edit to the workflow.
- **A decision about a change** goes into the PR body under Decisions. Write no plan docs.
- **After adding or removing a skill**: update the tables in `README.md` and in the plugin's own
  `README.md`, the plugin's `plugin.json` (version and description) and `.claude-plugin/marketplace.json`.
- **A change to a plugin skill reaches a project** when the project updates the plugin. Nothing is
  propagated by hand.
- **A change to a skill under `skills/`** does not reach a project that copied it. Say in the PR
  body which projects hold a copy, when you know.
