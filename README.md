# Claude Code Skills

The skills this team loads in its projects: a set of installable plugins, plus a few skills that a
project copies by hand.

## Plugins

Installed through this repo's marketplace (`.claude-plugin/marketplace.json`) with
`/plugin marketplace add` and `/plugin install`. A plugin's folder holds the only copy of its
skills.

| Plugin | Skills | Description |
|--------|--------|-------------|
| [core-skills](plugins/core-skills/) | [install](plugins/core-skills/skills/install/), [plan-feature](plugins/core-skills/skills/plan-feature/), [build](plugins/core-skills/skills/build/), [pr](plugins/core-skills/skills/pr/), [shepard](plugins/core-skills/skills/shepard/), [fix-bug](plugins/core-skills/skills/fix-bug/), [worktree](plugins/core-skills/skills/worktree/), [sync-worktrees](plugins/core-skills/skills/sync-worktrees/) | Plan, build and ship a change in any project; reads `.claude/project-context.md` for project-specific facts |
| [kendo-pm](plugins/kendo-pm/) | [kendo-cli](plugins/kendo-pm/skills/kendo-cli/), [triage-reports](plugins/kendo-pm/skills/triage-reports/) | For any project that tracks its issues in [Kendo](https://kendo.dev); depends on `core-skills` |
| [context-economy](plugins/context-economy/) | [handoff](plugins/context-economy/skills/handoff/) | Handoffs that survive a context reset: every compaction becomes a verified handoff written from the live session, and a `/clear` hands the next conversation the one the cleared session wrote |

### How a change moves

```
plan-feature  →  planning page  →  build  →  pr  →  shepard
                  (developer says yes)       (decisions, proof and risk in the PR body)
```

`fix-bug` covers a bug from reproduction to PR. `worktree` starts the branch for either.

No skill writes a plan, a decisions file or a task list into a repo. The goal and the checks for
done live in the issue, the plan is a page for the developer, and each decision goes into the PR
body. [The core-skills README](plugins/core-skills/README.md#where-a-plan-and-its-decisions-live)
has the full table.

## Skills a project copies by hand

No plugin ships these. A project that wants one copies its folder into `.claude/skills/` and
adapts it. Each names the stack or the tool it is written for.

| Skill | For | Description |
|-------|-----|-------------|
| [startup](skills/startup/) | Laravel + Vue + MinIO | Set up a project so the app answers on its URL: services, env files, backend, frontend |
| [release-cli](skills/release-cli/) | Go + GoReleaser | Tag and release a Go CLI through GoReleaser on a tag push |
| [nightwatch-mcp](skills/nightwatch-mcp/) | Nightwatch | What a session cannot see about the Nightwatch MCP server: the IDs convention and how issues reopen |
| [memory-hygiene](skills/memory-hygiene/) | any | Audit the project's memory files against the repo, with a dry run before any delete |

## Writing a skill

- [docs/contributing.md](docs/contributing.md): how to add or change a skill.
- [docs/best-practices.md](docs/best-practices.md): what belongs in a skill, and what belongs in a
  hook, a deny rule or CI instead.
- `templates/skill-template/` and `templates/agent-template.md`: starting points.

Three files in `templates/` are not skeletons. `pr-screenshots.md`, `project-context-template.md`
and `browser-reference-template.md` are the canonical sources of references that core-skills
ships; `.githooks/pre-commit` copies each over its mirror in `plugins/core-skills/references/`.

## Maintaining this repo

The **librarian** agent (`.claude/agents/librarian.md`) scans other repos for skills worth sharing
and compares them with what this repo holds:

```
> Check my repos for new skills
```

After each new model, read the skills again for structure the model no longer needs. A rule that a
weaker model needed costs tokens and blocks a current model's judgement.
