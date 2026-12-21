# Changelog

Releases of the `kendo-pm` plugin. Releases before 0.9.0 are recorded in their release commits
only (`git log -- plugins/kendo-pm/.claude-plugin/plugin.json`).

## [0.10.0] - 2026-12-21

### Removed

- The `prepare-issue` skill. `core-skills`' `worktree` skill cuts the branch and the worktree, and
  the Kendo MCP server's one `start-work-on-issue-tool` call does the board: assignee, lane,
  sprint and branch link. Its check of an issue's acceptance criteria against the project's
  Accepted failures moved to `triage-reports`, where the issue is written.

### Changed

- `kendo-cli` is cut from 528 lines to its traps. The command tables and examples repeated what
  the CLI prints about itself: the skill now says once how to read the commands from the CLI
  (`kendo commands --json`, `kendo <command> --help`). It keeps what the help does not say: a
  person must log in, the active tenant and project are shared by every session on the machine,
  which reads are cut short, how an epic's lists keep their ticks and links, a time without an
  offset, and a dismissal that cannot be corrected. New: a search matches several words as one
  phrase, measured on CLI 0.16.0.
- `kendo-cli` names the last section of an issue `What done looks like`, as the issue templates
  do. It said `Testing`.
- `triage-reports` names each tool by its own name and says once that the prefix holds the name
  the user gave the Kendo server. It hard-coded `mcp__kendo__`.
- `triage-reports` holds the acceptance criteria it writes against the project's Accepted
  failures before it promotes.
- `triage-reports` sets labels with `label_ids` in the promote call, reads the whole queue before
  it states a count, and reads a cut description in full: the server's tools changed.
- `triage-reports` and `agent-ready.md` point at `/core-skills:plan-feature`, `/core-skills:build` and
  `/core-skills:pr`.

## [0.9.0] - 2026-12-07

### Removed

- The `kendo-mcp` skill. The Kendo MCP server now serves it (from
  `backend/resources/skills/kendo-mcp/` in `script-development/kendo`, KD-2382 and KD-2383), so a
  client connected to the server gets the copy that matches the server's tools. A session with
  this plugin and a server connection used to list `kendo-mcp` twice, with different text
  (KD-2394). A client without a server connection, such as `claude -p`, Desktop chat or an
  API-key user, no longer gets the skill; `tools/list` still describes every tool.

### Moved

- `kendo-mcp/references/setup.md` → `references/setup.md`: connecting to the server can't come
  from the server.
- `kendo-mcp/references/agent-ready.md` → `triage-reports/references/agent-ready.md`, its only
  reader.
- `kendo-mcp/references/issue-templates.md` → `kendo-cli/references/issue-templates.md`, a copy
  of the served file for `kendo-cli` users without a server connection. It now carries the served
  text, which drops the `mcp__kendo__` prefix and the catalog skill names. `triage-reports` reads
  the served skill's copy.
