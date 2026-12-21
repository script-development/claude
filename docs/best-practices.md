# Writing a skill

A skill holds what a capable model cannot see from the code: the team's rulings, the traps, the
facts someone measured, and the order of steps where order matters. Everything else in a skill
costs tokens in every run and gets in the way of the model's own judgement.

Read this before you add a step, a role, a rule or a check to a skill.

## How a skill loads

```
skill-name/
├── SKILL.md       the skill: frontmatter and body
├── references/    detail that only some runs need
└── scripts/       work that must run the same way every time
```

- **The description** (frontmatter) is in every session's context. It decides whether the skill
  is used.
- **The body** loads whole when the skill starts.
- **A reference file** loads only when the body sends the model to it. A script can run without
  being read at all.

So detail that one situation needs goes into `references/`, and the body says when to read which
file. The other situations do not pay for it.

## The description

Say what the skill does and when to use it, in a few sentences.

> Write the changelog entry for a release from the pull requests merged since the last tag. Use
> when the developer asks for a changelog, release notes or what changed between two versions.

Leave out the long list of trigger phrases. Every installed skill's description is in every
session, so a long one costs all of them. A description that claims more situations than the
skill serves also loads the skill where it does not help.

## The body

**Open with what the skill is for and what done means.** A model that knows the goal and the
state that ends the work chooses its own steps, and it handles the case the skill did not foresee.

**Prescribe steps only where order or completeness matters.** A release is such a case: the tag
must sit on the right commit before it is pushed. Reading a branch is not. Number the steps that
need it, say why the order holds, and leave the rest to the goal.

**Give each rule its reason, and say when it applies.** One clause is enough. The reason lets the
model apply the rule to a case the rule's words do not cover. It also shows when the rule can go:
remove a rule whose reason is gone.

> Instead of: "Always validate the input schema before processing."
> Write: "Validate the input schema first: malformed input causes silent failures downstream
> that are hard to trace back."

**Keep traps, measured facts and rulings.** They are the value of a skill. A trap is something
that looks right and fails. A measured fact is a number or a behaviour that someone observed. A
ruling is a decision the team made. When you shorten a skill, these lines stay.

**Do not repeat what the model can see.** Claude Code already knows how to stage and commit, and
how to read a branch. A tool lists its own commands and options. A skill that repeats them goes
stale when the tool changes.

**No capitals in place of a reason.** IMPORTANT, MUST and NEVER in capitals, "mandatory" and
"non-negotiable" give the model nothing to reason with, and they make the lines around them look
optional. State the rule once, with its reason.

**No score that must reach a number, and no review in the middle of the work.** Check finished
work once, against its criteria, and limit the retries. A gate on a score invites a rerun until
the number passes, and a number hides the reason behind it.

**No cap on tool calls.** A cap ends the work at a count, not at the goal. State the goal and
what done means.

**When you loosen a rule, do not replace it with a threshold.** Give the reason and the signal to
read. "Run it yourself when the install takes seconds; a helper pays when independent installs
each take minutes" lets the model decide. "Use a helper for more than three installs" does not.

**Give an unattended session a way out.** Say what to report, and to whom, when the task cannot be
finished or its premise is wrong. Without that, a session either stops in silence or pushes on.

**Give an example when the form of the output matters.** A model follows an example closely, so
say which parts of it are fixed and which are only an instance.

**Write for more than one project.** A shared skill runs on different stacks. Read the
project's facts from the project (for the core-skills plugin: `.claude/project-context.md`), and
do not name one framework as if every project used it. A skill written for one stack says so at
the top.

## Roles and helper agents

Free an existing role before you add a fixed one. A skill that always starts a planner, a builder
and a reviewer pays for three contexts and two handoffs, also when the change is one line.

Make no delegation fixed. Say when a fresh agent is worth it, and leave the choice to the session:

- **A second read of finished work.** A reader who did not write the change sees what its author
  reads past.
- **An independent search.** The session needs the conclusion, and not the files the search opened.

A fresh agent starts without the session's context, and its report drops detail. For work the
session can do in a few calls, the handoff costs more than it saves.

An agent's definition gives its goal and what it reports. It lists only the tools the role needs:
an agent that must not write gets no tool that writes. `templates/agent-template.md` is the start.

## Where a rule belongs

A sentence in a skill is a preference. The model weighs it against everything else it reads. That
is right for most rules, and it is the reason a rule needs its reason.

A rule that may never break does not belong in a sentence, because one miss does the damage.
Put it where nothing weighs it:

| The rule is | It belongs in |
|---|---|
| A preference, a default, a way of working | The skill, with its reason |
| A command that must never run | A deny rule in the project's `.claude/settings.json` |
| A condition a pattern cannot express | A hook |
| A property of the code or of a branch | CI, or branch protection on the git host |

The skill then states the rule once, with its reason, as its default. Which rules a project
holds without exception is that project's decision: `/core-skills:install` asks, and the answer
lives in the project's `.claude/project-context.md` § Enforced rules. A shared skill never
decides it for every project.

## After a new model

Read the skills again for structure the model no longer needs. A step, a role or a check that a
weaker model needed is a cost for a current one.

## Testing a skill

Run the skill on a few prompts that a developer would really type, and read what it does. Look
for a line the model ignored, and for a line it followed where its own judgement would have been
better. Both are candidates to remove.

For a skill where the quality of the output matters, the `skill-creator` plugin runs test prompts
with and without the skill and shows the results side by side:

```bash
claude plugin install skill-creator@claude-plugins-official
```
