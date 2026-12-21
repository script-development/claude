# The machine's tooling

Goal: the command-line tools and MCP servers the project's workflow needs are installed and logged
in. Done means `gh auth status` passes and every MCP server the project names answers a call.

Each login here is a browser flow that only the developer can complete. Ask them to complete it,
then test again. A helper agent in the background cannot ask: it reports which logins are left.

## Scoop, on Windows only

The team installs PHP, Composer and Node with Scoop on Windows, so Scoop comes first:

```bash
scoop --version
powershell -Command "Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser; Invoke-RestMethod -Uri https://get.scoop.sh | Invoke-Expression"
```

Run the second line only when the first one fails.

## GitHub CLI

```bash
gh --version
gh auth status
```

Install a missing `gh` with the machine's package manager. When it is not logged in, run
`gh auth login` and ask the developer to complete the flow.

## The project's MCP servers

Skip this part when the project names no MCP server.

- A server in `.mcp.json` at the project root is already defined for every checkout. It needs no
  `claude mcp add`.
- A server that only the project's `CLAUDE.md` names is added once, for the user:

  ```bash
  claude mcp add --scope user --transport <transport> <name> <url>
  ```

  Take `<transport>`, `<name>` and `<url>` from the project's docs. `--scope user` makes the server
  available in every worktree. It also makes it available in every other project on this machine,
  so tell the developer. The command needs `claude` on `PATH`.

Then call one simple tool or resource of each server. When the call returns an authorization
error, give the developer the URL from the error, and test again after they logged in. The login
is stored per machine, so it then works in every checkout.

## Report

Name each tool and server with its state: ready, installed now, or waiting for the developer's
login.
