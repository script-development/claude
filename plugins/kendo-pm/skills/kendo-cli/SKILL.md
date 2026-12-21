---
name: kendo-cli
description: |
  Work with Kendo from the terminal through the `kendo` CLI: issues, the board, sprints, epics,
  labels, reports, time entries and token usage. Use it when a task reads or writes Kendo and the
  Kendo MCP server is not connected, or when one shell command is simpler than a tool call. It
  holds what the CLI's own help does not say: the traps that end in a wrong write or a wrong count.
---

# Kendo CLI

The `kendo` CLI reads and writes a Kendo tenant from the shell. It reaches the same backend as the
Kendo MCP server, so use whichever the session has.

Done means: the command ran against the tenant and the project you meant, a write changed only
what you meant to change, and a number you report came from a read that was not cut short.

## Read the commands from the CLI

This file lists no commands. The CLI describes itself, and its own text matches the installed
version.

- `kendo commands --json` prints every command with its flags and a one-line description.
- `kendo <command> --help` prints the long text. Read it before a write, because it holds what
  the one-line description leaves out. Only the long help of `issue label set` says that the
  command replaces every label on the issue.
- An unknown command or flag means an older binary. `kendo update --check` compares the installed
  version with the newest, and `kendo update` installs it. The epic commands `view`, `tick` and
  `untick`, and the epic flags `--goal`, `--assignee`, `--wish` and `--check`, need 0.16.0 or later.
- Not installed: `curl -sSL https://central.kendo.dev/cli/install.sh | sh` puts the binary in
  `~/.local/bin`.

## Login needs a person

`kendo auth login` waits on the keyboard, and a person approves the login in a browser. An agent
cannot do either. When a command answers that the tenant is not logged in, ask the user to run
`kendo auth login --tenant <host>` themselves.

With no person in the session, report the missing login as the blocker and leave the Kendo part
of the task undone. A retry does not fix it.

`kendo project select` without a code waits on the keyboard too. Pass the code.

## Name the tenant and the project on a write

The CLI stays logged in to several tenants, and each tenant has its own active project. The active
tenant and every active project live in one file, `~/.config/kendo/config.yaml`, shared by every
shell and session on the machine. `kendo auth switch` and `kendo project select` change that file
for all of them. A write that relies on the active tenant or project lands where the last switch
pointed.

- `--tenant <host or subdomain>` and `--project <CODE>` hold for one command and are never saved.
  Put them on a write when another session may share the machine, or when you did not set the
  active ones yourself. `KENDO_TENANT` works like `--tenant`. The flag wins over the variable, and
  the variable wins over the active tenant.
- Without them, `kendo auth status` and `kendo project view` show where a write will land.
- A user has a different numeric id in every tenant. `--assignee` on `issue create`,
  `issue update` and `report promote` takes that id, so read it in the tenant you write to:
  `kendo --tenant <tenant> user me --json`.
- `issue my`, `search`, `team list` and the `user` commands need no active project. Do not select
  one for them.
- `--project` also reaches an archived project. `project select` does not accept one.

## Reads that show less than there is

- **A search matches several words as one phrase.** Measured on CLI 0.16.0 against one issue: two
  words that stand together in its title, in that order, find it. The same two words reversed
  find nothing, and so do two words of the title that do not stand together. `kendo search` and
  `kendo issue search` both behave so. Search one word at a time before you conclude that no issue
  exists, because a missed match becomes a duplicate issue.
- **Count with `issue count`.** `issue search` stops at `--limit` (500 at most), and the `board`
  table cuts every column at 6 rows (`--rows 0` or `--json` shows all). A count taken from either
  is too low.
- **`issue list`, `sprint todo` and `board` filter on the client.** They fetch the project's whole
  issue list first. `issue search` and `issue count` filter on the server.
- **A cut result says so on stderr, in its last line.** Keep stderr visible when the result feeds
  a decision, and keep it out of a pipe that parses `--json`.
- **An exclusion keeps the issues that have no value.** `--exclude-assignee`, `--exclude-epic` and
  `--exclude-sprint` leave unassigned issues, issues without an epic and backlog issues in the
  result. Exclude `none` too to drop them.

## Epics

`--wish` sets the list Done when, and `--check` sets the list What done looks like.

- **Each flag replaces its whole list.** Pass every line you keep, in order. A flag you leave out
  leaves its list as it is.
- **The text of a line is its identity.** A line with exactly the text of a stored one keeps that
  item, so a kept wish keeps its tick and its issues. A reworded wish is a new wish: its tick and
  its links are gone. After a reword, link the issues again in the same call and tick the wish
  again when it was ticked.
- **A trailing bracket links a wish to issues**: `--wish "The customer can pay [PROJ-0011, PROJ-0012]"`.
  No bracket keeps the stored links, and `[]` removes them. A bracket that holds anything but
  issue keys or ids stays part of the text.
- **A wish links only issues that are in the epic.** So `epic create` refuses a bracket. Create
  the epic, put the issues in it with `kendo issue update <ref> --epic <id>`, then link them with
  `epic update`.
- **Status is derived, so no flag closes an epic.** With wishes, the epic is Closed once every
  wish is ticked, even with issues still open. Without wishes, it is Closed when it has issues and
  all of them are in the project's last lane. A save never ticks a wish: `epic tick` does.

## Time entries

`--started-at` without a UTC offset is stored as UTC, not as local time. Write the offset:
`2026-03-16T09:30:00+01:00`, or `Z`.

## Reports

`report dismiss` keeps the report, with its reason. `report delete` removes it for good, so a
triage dismisses. A dismissal cannot be corrected: Kendo refuses a second dismiss, and no command
edits a report. Settle `--category` and `--note` before the call.

## Writing an issue

Write the description of a new issue, or of a report you promote, against the templates in
[`references/issue-templates.md`](references/issue-templates.md). The file is a copy of the one
the Kendo MCP server's `kendo-mcp` skill serves, so it works without a server connection.

- Feature: User Story, Context, Acceptance Criteria, Scope, What done looks like.
- Bug: Problem, Cause, Acceptance Criteria, Scope, What done looks like. With the cause unknown,
  the steps to reproduce take the place of Cause and Acceptance Criteria.
- Task: a direct description that ends with What done looks like.

A description that stops at the `As a [role]…` line, or that follows a structure of its own, does
not match the other issues on the board.
