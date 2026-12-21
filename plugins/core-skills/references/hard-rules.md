# Rules that may never break

A sentence in a skill is a preference: the model weighs it against everything else it reads. Most
rules are fine that way. A few are not, because one miss loses work or publishes something. Those
are held by something that does not weigh: the git host, CI, a deny rule or a hook.

The skills in this plugin state each of these rules once, with its reason, and point here. This
file says where each one is really held. `/core-skills:install` reports which of them a project's
settings already hold.

## The rules

| Rule | Why | Held best by |
|---|---|---|
| No push to the integration branch | Work reaches it through a reviewed PR only | Branch protection on the git host |
| No force-push | It rewrites commits a reviewer already read, and can drop a colleague's push | Branch protection for protected branches; a deny rule for the rest |
| No `--no-verify` on a commit or a push | The hooks it skips are the project's own checks | CI that runs the same checks, so a skipped hook still fails the PR; a deny rule beside it |
| Reply in a review thread before the push that answers it | A reviewer who sees new commits and no reply reads the thread as ignored | The order of steps in `/core-skills:shepard`; nothing outside the session can hold it |
| Do not resolve a reviewer's thread | The reviewer decides whether a finding is answered. A resolve hides the thread from people and settles nothing | A hook on the resolve call; a review bot that keeps reading a thread someone else resolved |

A project may decide that one of these does not hold for it. Then it leaves that guard out. It
does not leave the guard in and ask a skill to look away.

## The git host first

Branch protection is the only guard a session cannot route around, and it also covers people.
On the integration branch: require a pull request, require the CI check, and block force-pushes.
With that in place the first two rules cannot break on the branch that matters, whatever a
session runs.

## Deny rules

A deny rule in the project's `.claude/settings.json` refuses a command before it runs, for every
session in the repo:

```json
{
  "permissions": {
    "deny": [
      "Bash(git push --force *)",
      "Bash(git push -f *)",
      "Bash(git push --force-with-lease *)",
      "Bash(git commit --no-verify *)",
      "Bash(git push --no-verify *)"
    ]
  }
}
```

Know what such a rule does and does not do:

- A deny rule from any settings file wins over an allow rule from any other. A project-level deny
  also binds a developer whose own settings allow the command, so the team decides it together.
- The rule matches the command text as the session writes it. It does not match the same program
  called in another form: `Bash(git push *)` does not stop `git -C . push origin main`. Claude
  Code's own documentation calls patterns that constrain arguments fragile.
- So a deny rule stops the plain mistake, not a determined route around it. It is the second
  guard, behind the git host and CI.

## A hook, when a pattern is not enough

A `PreToolUse` hook is a script that sees every Bash command before it runs and can refuse it. It
reads the command from `tool_input.command` in the JSON on its stdin. Exit code 2 refuses the
call, and the script's stderr is shown to the model as the reason. A project wires it in
`.claude/settings.json`:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "\"${CLAUDE_PROJECT_DIR}\"/.claude/hooks/git-guard.sh" }
        ]
      }
    ]
  }
}
```

Write the hook in the project, with a test beside it, when the project has a rule a pattern
cannot express: a push whose target is the integration branch, a force flag at any position, a
call that resolves a review thread. Make its message say what to do instead. A refusal that only
says no invites a second spelling of the same command.

This plugin ships no such hook. A hook in a plugin runs in every project that enables the plugin,
and which of these rules hold is each project's decision.

## When a guard refuses

A refusal is an answer, not an obstacle. The session reports what it tried and why it was
refused, and does not look for another spelling of the command.
