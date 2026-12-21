# Changelog

Releases of the `kendo-pm` plugin. Releases before 0.9.0 are recorded in their release commits
only (`git log -- plugins/kendo-pm/.claude-plugin/plugin.json`).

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
