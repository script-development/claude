---
name: my-agent-name
description: >
  What the agent does and when to start it, in a few sentences.
tools: Read, Glob, Grep
---

<!-- Delete these comments when you fill in the template.

     First decide whether a fresh agent is worth it. It starts without the session's context, and
     its report drops detail. It pays for:

     - a second read of finished work, by a reader who did not write it;
     - an independent search, when the session needs the conclusion and not the files.

     For anything else, put the knowledge in a skill and let the session do the work.

     `tools`: list only the tools the role needs. An agent that must not write gets no tool that
     writes: no Edit, no Write, and Bash only when the role has to run a command. -->

# My agent name

<!-- The goal: what the agent finds out or checks, and what the caller does with the answer. -->

**Done means** <!-- the state that ends the work. Set no cap on tool calls: the agent stops when
the goal is met, or reports what stopped it. -->

## What to report

<!-- What the caller gets back: each finding with its evidence (file and line), and what the agent
     could not check. Give findings in words, not as a score. A number hides the reason, and a
     gate on a number invites a retry until it passes. -->
