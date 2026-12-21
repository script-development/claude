---
name: nightwatch-mcp
description: |
  Check an application's errors and slow requests in Nightwatch through its MCP server: triage
  exceptions, look into a slow route, job or command, and resolve or ignore an issue. Use when the
  developer asks about production or staging errors, application health or Nightwatch. It holds
  the team's convention for the application and environment IDs, and what the server's tool list
  does not say.
---

# Nightwatch

Answer a question about an application's errors or slow requests from Nightwatch. **Done means**
the developer has the answer with the evidence from Nightwatch (the issue, its stack trace, how
often it happens), and the project's `CLAUDE.md` holds the IDs for the next session. The server's
own tool list describes the tools; this skill holds the rest.

## The IDs are written once, in the project's CLAUDE.md

The issue tools take the application ID, and an environment ID to narrow a call to one
environment. Read both from the `Nightwatch` section of the project's `CLAUDE.md` (root or
`.claude/`). Look them up with `list_applications` and `list_environments` only when that section
is missing, or when the developer asks. Then give the developer this table to record, so that the
next session skips the lookup:

```markdown
## Nightwatch

| Key | Value |
|-----|-------|
| Application | <name> |
| Application ID | <uuid> |

| Environment | ID | Deploys from | URL |
|-------------|----|--------------|----|
| Production  | <uuid> | <branch> | <url> |
| Staging     | <uuid> | <branch> | <url> |
```

## What the tool list does not say

- **A resolved issue reopens by itself when it happens again.** So mark an issue `resolved` once
  its fix is applied, and do not keep it open to watch it.
- **`ignored` stops the notifications.** Use it for an issue the team knows and accepts.
- **The "Deploys from" branch dates an issue.** When an issue first appeared right after a deploy,
  read the recent commits on the branch its environment deploys from.
- **A comment records a finding.** Add one when the developer asks, or to record a root cause or
  an applied fix. A comment that only says you saw the issue adds noise to it.
