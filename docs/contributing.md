# Contributing

Read [best-practices.md](best-practices.md) first. It says what belongs in a skill, and what
belongs in a deny rule, a hook or CI instead.

## Where things live

- **`plugins/<plugin>/skills/<name>/SKILL.md`** is the one copy of a skill the team installs.
  There is no second copy in this repo. A change reaches a project when the project updates the
  plugin.
- **`plugins/<plugin>/references/`** holds files that several skills of one plugin read. A skill
  links to one as `../../references/<file>`.
- **`skills/<name>/`** holds skills that no plugin ships. A project copies the folder into its own
  `.claude/skills/` by hand and adapts it. A later change here does not reach that copy.
- **`.claude/agents/librarian.md`** is this repo's own upkeep agent. There is no root `agents/`
  folder, and no plugin ships an agent: a skill says when a fresh agent is worth it.
- **`templates/`** holds the starting points for a new skill and a new agent, and the canonical
  sources of three references that core-skills ships (see each file's header comment).
- **`docs/plans/`** is history. No new plan docs are written there.

## Adding a skill

Decide first where it goes. A skill every project should get goes into a plugin. A skill for one
stack or one tool, which only some projects want, goes into `skills/`.

1. Copy the template into place:

   ```bash
   cp -r templates/skill-template plugins/<plugin>/skills/<name>   # a plugin skill
   cp -r templates/skill-template skills/<name>                    # a skill a project copies
   ```

2. Fill in `SKILL.md`: the frontmatter (`name`, `description`), what the skill is for, what done
   means, and what the model cannot see. Add `references/` or `scripts/` only when the skill needs
   them.
3. Run it on a few prompts a developer would really type, and read what it does.
4. Update the lists that name the skills:
   - the table in the root `README.md`;
   - for a plugin skill also the plugin's own `README.md`, its `.claude-plugin/plugin.json`
     (`version` and `description`) and the root `.claude-plugin/marketplace.json`.
5. Open a PR.

Removing a skill updates the same lists. Then search the repo for the removed name: no file may
still point at it.

## Changing a skill

- **A plugin skill:** bump `version` in the plugin's `.claude-plugin/plugin.json`. A project sees
  an update through that field. A plugin with its own `RELEASING.md` or `CHANGELOG.md` follows it.
- **A skill under `skills/`:** say in the PR body which projects hold a copy, when you know. Their
  copies do not change by themselves.
- When the description changed, update the lists from step 4 above.

## Adding an agent

Most work needs no new agent: the knowledge goes into a skill, and the session does the work.
An agent for this repo's own upkeep goes into `.claude/agents/`, from
`templates/agent-template.md`. The template says when a fresh agent is worth it and which tools
it gets.

## Decisions go into the PR body

A decision about a change to this repo (what was chosen, why, and the option that lost) goes into
the PR body, under `## Decisions`. Do not write a plan, a decisions file or a task list into the
repo. The PR is where a reviewer reads the decision, and it stays with the change in the history.

## Shell scripts and CI

CI (`.github/workflows/plugin-scripts.yml`) runs on every push to `main` and on every PR:

- **shellcheck** over every `*.sh` under `plugins/`. Warnings and errors fail the build. Silence a
  deliberate pattern with a targeted `# shellcheck disable=SCxxxx` and a reason, never file-wide.
- **Every `*.test.sh` suite** under `plugins/`, on ubuntu-latest and on macos-latest. The macOS
  job runs them under the stock `/bin/bash` (3.2). Suites are found by name, so a new
  `X.test.sh` beside its `X.sh` gets picked up without touching CI. Run them all locally with
  `bash .github/scripts/run-plugin-suites.sh`.

## Names

Lowercase with hyphens, short, and named after what the skill does: `fix-bug`, `sync-worktrees`.
The folder name is the skill's name, and it matches `name` in the frontmatter.
