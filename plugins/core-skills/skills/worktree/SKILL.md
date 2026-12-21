---
name: worktree
description: >
  Start work on a branch: cut a git worktree for it, or switch the current checkout to it, from
  the freshly fetched integration branch, with the env files copied and no upstream that points
  at the integration branch. The one way to make or resume a branch in a project. Use when the
  user wants a worktree, a new branch, to start or pick up an issue, to resume or review an
  existing branch in a checkout of its own, or to work on several things in parallel.
---

# worktree: start work on a branch

This skill is the one way to start work on a branch. It makes a new branch for an issue or an
idea, or resumes a branch that exists, and gives that branch a checkout: a git worktree of its
own, or the current checkout for a developer who works in one.

Done means all of this holds:

- the branch is checked out, and a new branch starts at the integration branch as origin has it
  now;
- a new branch has no upstream;
- a worktree has the primary checkout's env files;
- the dependencies are installed, when the work will run the code;
- the issue is in progress on the board, when the project's tracker can do that in one call;
- the developer has the hand-back.

What gets built on the branch is not this skill's business. When the request named only the
branch or the worktree, stop after the hand-back. When it also named the work, or another skill
runs this one as its first step, go on with that work in the new checkout.

## Name the branch

The script takes one branch name. Make it from the request:

| The request gives | The branch |
|---|---|
| An issue key | `<key>-<slug>`: the key, then a short kebab-case slug of the issue's title |
| Free text | a short kebab-case slug of it |
| A branch that exists | that branch, unchanged |
| A pull request | its head branch, unchanged |

- **The branch name holds the issue key, written as the tracker prints it**: `ABC-0141`, not
  `ABC-141`. A tracker that follows the code host's webhooks finds the issue by the key in the
  branch name. A branch without the key, or with a shortened key, leaves the issue where it was,
  and no error says so. When `## Worktrees` › House rules in `.claude/project-context.md` gives
  this project's own form, that form wins.
- **Look for a branch the issue already has before you make one.** After a `git fetch`,
  `git branch -a --list '*141*'` shows every branch that holds the issue's number, also one a
  colleague named by hand. Resume that branch. A second branch splits the work on one issue.
- **Ask only when the request gives nothing to name the branch from.** Otherwise pick a name and
  say which one you picked.
- **A request for several parallel checkouts names no work.** "Set me up three worktrees" is not
  text to turn into a slug: that gives one branch named after the request. Cut one worktree per
  slot on placeholder branches (`wt1`, `wt2`, …), say that the names are placeholders, and give
  the rename for later: `git -C <path> branch -m <branch>`. Do not invent issue keys and do not
  ask which issues: the developer asked for room, not for an assignment.

## Cut it

```bash
bash <skill dir>/scripts/cut.sh <branch>                  # a worktree for the branch
bash <skill dir>/scripts/cut.sh --here <branch>           # the current checkout, no worktree
bash <skill dir>/scripts/cut.sh --base <other> <branch>   # a new branch off another branch
```

Run it from anywhere inside the repository. One call cuts one branch.

A worktree is the default. It leaves the current checkout and the app that runs from it as they
are, so a session can work beside the developer and beside other sessions. Use `--here` for a
developer who works in one checkout: they asked for a branch, not a worktree, and their editor
and their running app must follow the branch. Use `--base` for work that builds on a branch that
has not merged yet.

Cut with the script also where Claude Code's own worktree tool is at hand. That tool cuts from
the remote's default branch or from the local HEAD, and does not read this project's integration
branch. It can move the session into the worktree the script made, by its path.

**Find `<skill dir>` first.** A repo may check in its own copy of this skill under
`.claude/skills/`, and that copy wins because its team maintains it. Then comes this plugin's
install, then a user-level install:

```bash
skill_dir=
[ -d .claude/skills/worktree ] && skill_dir=$(cd .claude/skills/worktree && pwd)
if [ -z "$skill_dir" ]; then
  # sort -V, not the glob's own order: that order is lexical and ranks 0.3.0 above 0.22.0.
  skill_dir=$(for d in "$HOME"/.claude/plugins/cache/*/core-skills/*/skills/worktree; do
    [ -d "$d" ] && printf '%s\n' "$d"
  done | sort -V | tail -n 1)
fi
[ -z "$skill_dir" ] && [ -d "$HOME/.claude/skills/worktree" ] && skill_dir="$HOME/.claude/skills/worktree"
echo "skill_dir=$skill_dir"
```

No match means the skill cannot find its script: say so and stop.

### What the script does, and the trap each step guards

- **It fetches origin first, and stops when the fetch fails.** A branch cut from a stale
  `origin/<base>` starts behind, and nothing says so. Without the fetch, a branch that exists
  only on origin also reads as new and is cut a second time.
- **It picks the integration branch.** `integration_branch` in `.claude/project-context.md`
  when set, else `origin/development`, then `origin/develop`, then the remote's default branch.
  A base that somebody named, in that file or with `--base`, and that origin does not have is
  refused. Detection does not replace it.
- **A new branch gets no upstream.** A branch cut from `origin/<base>` tracks `origin/<base>` by
  default. Measured on git 2.53: with `push.default=upstream` a plain `git push` then lands on
  the integration branch, and with git's default it refuses and offers
  `git push origin HEAD:<base>` as its first suggestion. The script cuts with `--no-track`. Whether
  a push to the integration branch can happen at all is the project's to settle with branch
  protection: `.claude/project-context.md` § Enforced rules.
- **A branch that exists is resumed as it is.** It keeps its commits and its own upstream, and
  `--base` does not move it. A branch that exists only on origin is checked out with that branch
  as its upstream, so a push goes back to the same pull request. When a resumed branch tracks
  the integration branch, the script warns and prints the command that drops the upstream. It
  does not change a branch it did not make.
- **A branch is never forced out of the checkout that has it.** Git allows a branch in one
  checkout at a time. A branch that already has a worktree gets that worktree back. A branch
  that the primary checkout holds is refused with the path, and so is `--here` for a branch
  that another checkout holds.
- **The worktree lands in `.claude/worktrees/<branch>`**, with `/` in the branch name as `-`, or
  where `worktree_dir` in `.claude/project-context.md` says. A path that exists is not reused:
  the script appends `-2`, then `-3`.
- **No tracked file changes to make room for it.** When the project's `.gitignore` does not
  cover the worktree's folder, the script adds it to `.git/info/exclude`, the ignore list that
  is never committed. Git then ignores the folder, but a tool that sweeps the whole repository
  root still sees it: a container build context, a test runner that globs from the root, an
  editor's index. When this project has such a tool, set `worktree_dir` to a folder beside the
  repository.
- **It copies the primary checkout's gitignored `.env*` files** to the same relative paths.
  Tracked files come from git. A file under an ignored folder does not travel. A file the
  worktree already has is kept, because a difference is more often a deliberate override than
  drift. `/core-skills:sync-worktrees` catches a worktree up later.
- **It installs nothing and starts nothing.** It lists the lockfiles it found, with the install
  command each asks for.

A refusal ends with a non-zero exit and one line that says what to do. Do not redo the cut by
hand with git: every refusal guards one of these traps. Report the line to the developer. An
unattended session puts it in its report and stops there.

## After the cut

The script prints the hand-back: the path, the branch, the base, the env files it copied, the
installs the lockfiles ask for, and its warnings. Three things are left to the session, because
each needs a judgment the script cannot make.

**Set it up.** When `## Worktrees` › Setup in `.claude/project-context.md` exists, it replaces the
`Deps:` lines: run its commands and respect what it says not to run. Otherwise run the installs
the hand-back lists. Skip them when the session will only read the code, such as a review:
reading needs no dependencies. The script knows the lockfiles of Composer, npm, pnpm, yarn, uv
and poetry, at the root and one level down. Add no setup of your own: no services, no
databases, no ports. Those differ per project, and a guess provisions the wrong thing.

**Pass the shared-state warning on when more than one checkout will run at once.** The copied
env files point the worktree at the same database, ports, cache, queue and bucket as the primary
checkout. The second checkout does not fail on that. It uses the first one's state, and the
symptom comes later: a migration that nobody ran, a frontend that talks to the wrong backend.
When `## Worktrees` in `.claude/project-context.md` holds this project's arrangement, follow it.
When it does not, name the keys from the warning and leave the decision to the developer.

**Update the board.** When the work has an issue and the project's tracker has one call that
starts work on an issue, make that call once after the cut, with the branch name. The tracker
skill is the one `issue_tracker_skill` in `.claude/project-context.md` names. The
[project context template](../../references/project-context-template.md) gives the default for
an unset field. With no tracker, or a tracker without such a call, leave the board alone: the
branch name holds the key.

Then give the developer the hand-back: the script's lines, what you installed, what the board
call changed, and one line per house rule from `## Worktrees`. Say so when the project has no
`.claude/project-context.md` and the cut ran on defaults.

## What the project context file holds

`.claude/project-context.md` at the repository root holds this project's own facts. A project
without the file is fine: the skill runs on its defaults.

- `integration_branch` and `worktree_dir`: the script reads both.
- `issue_tracker_skill`: the tracker skill for the issue's title and for the board call.
- `## Worktrees`: Setup, Gates and House rules. Read it after the cut and follow it. House rules
  hold what the code does not show, such as the form of the issue key in a branch name, or state
  that a worktree shares with the primary checkout.

When a project earns a fact of this kind, write it there: an integration branch that detection
gets wrong, setup beyond the lockfiles, a shared resource and its arrangement. Write only what
was verified in that project, with the reason it is true. These sections replace the defaults,
so the skill follows a wrong line and does not fall back. `/core-skills:install` makes the file
when the project has none.

## When the branch has merged

`git worktree remove <path>` takes the worktree away. It refuses when the worktree holds
modified or untracked files. Read them before you pass `--force`, because they exist nowhere
else. The local branch stays until you delete it.
