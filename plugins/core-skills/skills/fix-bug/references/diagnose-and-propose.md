# Diagnose and propose

How to get from a reproduced bug to a proposal the developer can say yes to. No shipping code is
edited on the way: only tests and tagged debug logs. The yes comes first because the proposal is
where a wrong diagnosis is cheapest to catch.

## Compare hypotheses before you settle on one

Before you name a root cause, write down several hypotheses and rank them. To anchor on the first
plausible idea is the most common failure in debugging. With more than one on the table, you
compare them. With one, you only look for what confirms it.

Each hypothesis makes a prediction you can test:

> If `<X>` is the cause, then `<changing Y>` makes the bug go away, and `<changing Z>` makes it
> worse.

A hypothesis without a prediction is a feeling. Sharpen it or drop it.

When the ranking is unclear and the developer is there, show them the list before you add any
logs. They often know what changed last week or what is already ruled out. Do not wait for the
answer: go on with your first pick.

Skip all of this when a trace names the line. The cause is known, and a ranking of invented
alternatives costs time.

## The root cause

Read the code again with the reproduction and the ranking in hand. Name the mechanism, not the
symptom, in a few sentences with `file:line`. If you cannot write it that plainly, you do not
understand the bug yet: go back to the reproduction or sharpen the hypotheses.

## Debug logs: tag them

When a hypothesis needs a probe, one look in a debugger or a REPL is worth more than ten logs,
where the environment has one. When you do add temporary logs, give them all one tag, with four
fresh hex digits for this investigation. For example:

```
log.info('[DEBUG-a4f2] handler reached', { id })
```

Cleanup is then one command, and every hit is a leak:

```bash
grep -rn '\[DEBUG-a4f2\]' <source folders>
```

Untagged debug logs survive into the PR and into production output. Tagged ones are removed
together. Run the grep before the last commit.

## Separate the settled parts from the real choice

Before you write candidates, list the separate things the fix has to do. Sort each one:

- **Settled:** every reasonable implementer would do the same. One line, no debate. Example:
  "remove the dismissed id from the set".
- **Open:** more than one behaviour can be defended, and the developer has to pick. Example: "what
  a click does to the multi-select".

Only the open parts get candidates. State the settled parts up front ("we also do X") and build
them without more discussion. When the settled parts sit inside the candidates, the simple part
looks hard and the real decision gets lost. Candidates that agree on most points are the sign that
this step was skipped.

## The proposal

Write it in the chat, in this shape:

> **Bug:** the symptom, in one sentence.
> **Reproduction:** the test or the steps, as you wrote them down.
> **Root cause:** the mechanism, in two or three sentences, with `file:line`.
> **Why now:** when it helps: a recent commit, an edge case, a race.

Then the fixes. Each candidate has:

- **a name:** a short label, such as "Guard at the boundary";
- **the change:** one sentence on what code moves;
- **the cost:** what this approach costs in scope, complexity or risk.

Three rules for the candidates:

1. **Propose at least one**, also when it is obvious. The developer can then object before any
   code changes.
2. **Invent no alternatives.** A bug with one good answer gets one candidate, and a line that says
   so: "One candidate: the typo at `<file:line>` is the only place this branch is reached."
   Padding with weak options hides that there is nothing to choose.
3. **Recommend one** when there are two or more real candidates, with the reason in a line.

A long list of candidates is a sign that the root cause is not pinned down yet. Go back to it
before you ask.

When a trace names the line, the whole proposal is one short message.

## Ask for the yes

Ask with `AskUserQuestion` when the session has it, so that the developer answers with one click:

- **one candidate:** "Proceed with this fix" and "No, let's discuss";
- **several:** one option per candidate, and "Other / discuss".

Keep the labels to a few words. The costs are in the message above the question.

When the developer picks "discuss" or "Other", change the proposal and ask again. Write no fix
yet. When the diagnosis itself was wrong, correct the root cause before you ask again.

**When the developer dismisses the question** without picking an option, do not send it again
with other options or labels. The dismissal says that the question is framed wrong, and a
rearranged version usually makes it worse. Ask in plain words what they want to clarify. Two
dismissals in a row are a strong sign that the diagnosis drifted: go back to the root cause before
you ask again.

A session with no developer at hand sends the same proposal to whoever gave it the task; the
skill's last section says what to do when nobody answers.
