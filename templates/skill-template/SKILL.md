---
name: my-skill-name
description: >
  What the skill does and when to use it, in a few sentences. Example: "Write the changelog
  entry for a release from the pull requests merged since the last tag. Use when the developer
  asks for a changelog, release notes or what changed between two versions."
---

<!-- Delete these comments when you fill in the template. docs/best-practices.md explains each part.

     The description is in every session's context, so keep it to what the skill does and when it
     applies. A long list of trigger phrases costs every session and adds little. -->

# My skill name

<!-- What the skill is for, in one or two sentences. -->

**Done means** <!-- the state that ends the work, written so that someone can check it. -->

<!-- Say what to do when the work cannot be finished: what to report, and to whom. A session
     that runs unattended needs this. -->

## What the model cannot see

<!-- This part is why the skill exists. Keep only what a capable model would not find by reading
     the code or a tool's own help:

     - a trap: something that looks right and fails, with its cause;
     - a measured fact: a number or a behaviour that someone observed;
     - a ruling: a decision the team made, with its reason.

     Give each rule its reason and say when it applies, in one clause. A rule without its reason
     goes stale and nobody notices. Example:

       "Unset the upstream of a new branch cut from the integration branch. Git tracks that
        remote branch otherwise, and a plain `git push` then updates the integration branch."

     Leave out what Claude Code already does (how to stage and commit, how to read a branch) and
     what a tool lists itself (its commands, its options). A rule that may never break does not
     belong here as a sentence: see "Where a rule belongs" in docs/best-practices.md. -->

## The order

<!-- Keep this section only when order or completeness matters: a later step needs an earlier
     one, or a missed step does damage. Number those steps and say why the order holds.
     Otherwise delete the section. The goal and "done means" are enough for the rest. -->

## The report

<!-- What the skill hands back when it ends. Give a fixed form only when something reads the
     output by its form: a tool, or a person who compares one run with the next. -->

<!-- Optional files beside SKILL.md:

     my-skill-name/
     ├── SKILL.md
     ├── references/   detail that only some runs need; SKILL.md says when to read which file
     └── scripts/      work that must run the same way every time; give each a test beside it

     The whole body loads when the skill starts. Move detail that one situation needs into
     references/, so that the other situations do not pay for it. -->
