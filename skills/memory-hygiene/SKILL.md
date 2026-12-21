---
name: memory-hygiene
description: |
  Audit the Claude Code memory files of the current project against the repo as it is now: find
  memories that point at files or agents that are gone, that repeat a rule now written in
  CLAUDE.md, an agent or a skill, or that duplicate or contradict each other. It proposes a verdict
  per memory as a dry run and changes nothing until the developer approves. Use when the developer
  asks to clean or audit the memories, or after a refactor, a rename or a large CLAUDE.md change
  that may have made memories stale.
---

# Memory hygiene

Claude Code keeps a project's memories as separate `.md` files in one folder, with `MEMORY.md` as
their index. Over time some go stale: the rule moved into `CLAUDE.md`, the file a memory names was
deleted, or two sessions wrote the same thing twice.

This skill holds each memory against the repo and proposes what to do with it. **Done means** the
developer has a verdict for every memory, and the changes they approved are applied, with the
index in step. A run that ends at the proposal is also complete: the developer may approve nothing.

## Where the store is

Use the memory folder that this session's own instructions name
(`~/.claude/projects/<key>/memory/`). Do not build `<key>` from the working directory. Claude Code
replaces more characters than `/` when it forms the key (a dot becomes `-` too), so a built name
can point at a folder that does not exist. When the session names no memory folder, or the
developer wants another store audited, ask them for the path.

`MEMORY.md` is the index, not a memory. It has no frontmatter and holds one line per memory. When
memory files exist without it, say so first and put the rebuilt index in the proposal. The index
is what a session loads, so a memory without an index line is not seen.

## What the audit checks

Read `MEMORY.md` and every memory file. For each memory, check its claims against the repo in the
working directory.

- **Does what it names still exist?** Each file path, each agent (`.claude/agents/<name>.md`),
  each skill, and each link to another memory (`[[name]]`).
- **Is its rule written down elsewhere now?** Search `CLAUDE.md`, the agent files and the skill
  files for the memory's distinctive phrases, not for generic words. A rule that stands there in
  equivalent form makes the memory redundant.
- **Does another memory say the same, or the opposite?** The same claim twice is a merge
  candidate. For a contradiction, show both: the newer one usually wins, but the developer decides.

## The verdicts

| Verdict | When |
|---|---|
| **Keep** | The memory is valid, or you are in doubt. Name the doubt in the proposal. |
| **Edit** | The rule still holds, but the memory names a renamed file or agent, has a dead link, or its `description` no longer matches its body. |
| **Merge** | Two memories state the same rule from the same incident. Memories with overlapping topics but different rules, or from separate incidents, stay separate. |
| **Delete** | The rule is written down elsewhere in equivalent form. Or everything the memory names is gone and its rule does not apply beyond those things. Or it is a strict duplicate. |

Deleting too much is the usual failure of this audit. A memory is something the developer chose
to keep, so these are never reasons to delete or rewrite one:

- It is old, or it cites an old date or session. Age is not staleness.
- It describes a past incident. The reason behind a rule is often the part that matters.
- It was not used lately. Nothing records usage, so you cannot know that.
- You would phrase it differently. Flag a framing you doubt; do not edit toward your own.

## The dry run

Show the proposal and stop. Nothing is edited or deleted before the developer approves, because
the store is usually not under version control and a deleted memory is gone.

```markdown
## Memory hygiene: proposal

| # | Memory | Verdict | Reason |
|---|--------|---------|--------|
| 1 | `name-one.md` | Edit | Names the deleted agent `scout`; the rule still holds |
| 2 | `name-two.md` | Delete | Now in CLAUDE.md:102, in the same words |
| 3 | `name-three.md` | Merge | Same rule as `name-four.md` |

**Summary:** N keep · N edit · N delete · N merge
```

Below the table, give each change in full: the lines that change in an edited memory, the text of
a merged one, and the new `MEMORY.md` lines. The developer must be able to see exactly what will
happen.

## Applying

Apply only what the developer approved. When they approve some rows and not others, apply those
rows and leave the rest as they are.

- Write in the store's own style. Read a few memories first: frontmatter fields, a
  `**Why:**` / `**How to apply:**` body or free text, the link form.
- In `MEMORY.md`, change only the lines of the memories you changed, and keep the order.
- End with one line: how many were edited, merged and deleted, and that the index is updated.
