# Kendo PM

## Goal

A plugin bundling Kendo project-management skills, installed via this repo's marketplace
instead of copied by hand. For any project using [Kendo](https://kendo.dev) for issue
tracking; requires the Kendo MCP server (see [`references/setup.md`](references/setup.md)) or the
`kendo` CLI.

The `kendo-mcp` skill — the tool catalog and issue templates for the Kendo MCP server — is not in
this plugin. The Kendo MCP server serves it, so a client connected to the server gets the copy
that matches its tools. kendo-pm shipped its own copy until 0.9.0.

Unlike `core-skills`, this plugin is vendor-specific by design — every skill here assumes a
Kendo tenant, so a consumer without one has no reason to install it.

## Dependency on `core-skills`

No skill in this plugin needs a `core-skills` skill to do its own work: `kendo-cli` runs the
`kendo` CLI, and `triage-reports` calls the Kendo MCP server's tools. The manifest
(`.claude-plugin/plugin.json`) still declares `core-skills` as a `dependencies` entry, so
installing `kendo-pm` installs and enables `core-skills` too. Two things rest on it:

- `/core-skills:install` creates and tops up `.claude/project-context.md`, which `triage-reports`
  reads (see the next section).
- `triage-reports` sends a report that is too large for one issue to `/core-skills:plan-feature`.

See the [Claude Code docs on plugin dependencies](https://code.claude.com/docs/en/plugin-dependencies)
for how the resolution and the version constraints work.

## `.claude/project-context.md`

This plugin has no template of its own — `core-skills` already owns the canonical one
([`references/project-context-template.md`](../core-skills/references/project-context-template.md)),
and a project only needs to maintain one file regardless of which plugins it installs. A skill
below that reads a field states which one, in backticks; that always means "read this field from
`.claude/project-context.md`, falling back to the stated default when the field or the file
itself is absent" — see `core-skills`' own README for the fuller degrade-not-fail explanation.
`core-skills`' [`/core-skills:install`](../core-skills/skills/install/) creates or tops up that
file, scoped to the skills actually installed. A project that installed `core-skills` first and
adds `kendo-pm` later can re-run it: it adds only what's missing and never overwrites a value
already set. Today that re-run adds no new field — this plugin's one field,
`issue_tracker_project_id`, is also read by `core-skills`' own skills — but it can fill that
field in if it was left empty, once the Kendo MCP server this plugin requires is connected and
makes the project id discoverable. There's no `kendo-pm` install skill of its own: the
`core-skills` dependency above guarantees that one is always present.

`kendo-cli` reads no field: it takes its project from the CLI's own active project or from
`--project`. `triage-reports` reads `issue_tracker_project_id` and `references.agent_ready`, a
project's own `Ready for Agent` calibration. It also reads the body's **Review › Accepted
failures** section, the project's ruling on failures it will not guard against. It recommends
Dismiss for a report whose only producer is listed as not defended, and it keeps a guard against
such a failure out of the acceptance criteria of an issue it writes. Add a project-context
mechanism of this plugin's own only if a future skill needs a fact `core-skills`' template can't
already cover.

## MCP servers

This plugin bundles no MCP server. It needs one of these two ways to reach Kendo:

| Route | Used by | Setup |
|-------|---------|-------|
| Kendo MCP server | `triage-reports` | Connect it per Kendo tenant: [`references/setup.md`](references/setup.md). The server also serves the `kendo-mcp` skill |
| `kendo` CLI | `kendo-cli` | No MCP server needed |

Kendo can't be a `dependencies` entry in `plugin.json`: that field only lists plugins, and the
Kendo MCP server is a connection to your own tenant, not a plugin. The plugin can't ship its
config (`mcpServers`) either, because every tenant has its own server.

## Skills

| Skill | Description |
|-------|-------------|
| [kendo-cli](skills/kendo-cli/) | The traps of the `kendo` CLI that its own help does not state: login, the shared active tenant and project, reads that are cut short, epic lists. No MCP server required |
| [triage-reports](skills/triage-reports/) | Walk pending Kendo reports one-by-one; promote, combine, park, or dismiss with a reason recorded on the report; score promotions for `Ready for Agent` |
