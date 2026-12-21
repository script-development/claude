# crit: the reviewer's contract

crit is the reviewer in every repo this skill runs in. This file says how crit reads a PR and its
threads, and so how a reply lands. What differs per repo (the review state crit submits, the merge
signal, the board) is in the repo notes.

Everything here was read in crit's own code, with the file named so that it can be checked again
when crit changes: `backend/src/harness/threads.ts` and `prompts/threads.md`,
`backend/src/harness/judge.ts` and `prompts/judge.md`, `backend/src/delivery/render.ts`, and the
comment commands under `backend/src/commands/`. When crit changes how it reads threads, what
settles one, what it posts or which commands it takes, update this file.

## Recognising crit on a PR

- Login `crit-ai`. A review body carries `<!-- crit-review -->` and a
  `<!-- crit-findings: {head, issues, nitpicks, settled} -->` payload. The verdict is the
  headline: `**Crit approves**` or `**Crit requests changes**`.
- Its thread replies carry `<!-- crit-settled -->`. Its intro comment before the first review
  carries `<!-- crit-intro -->` (Dutch, CRIT-0199), its walkthrough comment
  `<!-- crit-summary -->`, and its answer to a command comment `<!-- crit-reply:<id> -->`
  (`backend/src/delivery/marker.ts`). None of these is a finding or a human comment.
- The latest verdict and its head:

  ```bash
  gh pr view <n> --json reviews --jq '[.reviews[] | select(.body | test("crit-review"))] | last | .body | split("\n")[0:5] | join(" ")'
  ```

  A verdict at an older head is stale and banks nothing. crit reviews every push again.

## 0 · Read the whole comment: the sites and the finder trace (CRIT-0200, 2026-09-12)

Every issue crit posts, inline or in the summary block for an issue that is not on the diff, ends
in a folded `<details>` block: `Finder trace · <lane> lane · not verified by the judge beyond the
text above`. It holds the finder's raw finding: **Claim**, **Consequence**, **Evidence** (the
paths and lines the finder read, with no length cap), one **Also traced by <lane> lane** paragraph
per duplicate that another finder filed, and the three tags. Nitpicks carry no trace. Renderer:
`backend/src/delivery/render.ts` `traceBlock`.

What to do with it, before any disposition:

- **The site list.** Every `path:line` in the **Sites** block under the judge's body, and in the
  trace. The judge puts every site where it verified the mechanism in its `sites` field, not in
  the body (`judge.md` § Writing rules — headline and body), and `render.ts` posts them as the
  **Sites** block. The Evidence names what the finder read on the way, which is a superset. A
  path written as `a dependency file` is a read under `node_modules/` or `vendor/`, never a site.
- **Read each site in the repo.** Keep the ones where the defect holds. The rest were reading.
  Then judge the mechanism that produces it at all of them (SKILL.md § Ground every disposition).
- **Trust.** The bold headline and the body are the judge's verified text. The trace is not.
  Where they differ, the body wins. An absolute in the trace ("only called by tests", "no other
  caller") is the finder's claim.
- **Round two: the Still open body.** When a thread stays open, the summary's `### Still open`
  entry carries the judge's body (what is still missing at this head) and the same trace. Read it
  before you touch the code again. The fallback `already filed, still open` appears when the judge
  did not rule on the thread.
- **The reply names the sites.** In the next round the judge reads the trace in the thread root.
  crit's comment is the root, so the trace rides into `open_threads`, cut at 6,000 characters per
  comment and 16,000 in all (`judge.ts` `THREAD_TEXT_CAP`, `THREAD_TOTAL_CAP`). The judge then
  rules whether the fix covered the sites. A FIX reply that lists the sites it changed lets the
  judge close the thread in one round.
- **The tags on an issue say little.** `pre_existing`, `code_change`, `no_runtime_path` and
  `unconfirmed` each route a finding to nitpick (`shared/src/finding.ts` `ROUTING_REASONS`), so
  an issue is always `introduced` or `adjacent`, `nothing` or `runtime_state`, `confirmed`. On a
  nitpick after an approval they matter: `pre_existing` is the outside-the-diff grade, and
  `proof_gap` says what would confirm an `unconfirmed` one.

## 1 · crit resolves its own threads. You do not.

`post.ts` runs `postReplies` and then `resolveSettledThreads`: crit replies with its evidence
sentence, stamped `<!-- crit-settled -->`, and then resolves the thread itself. Your job ends at
the reply (SKILL.md § Four rules of the cycle).

**A resolve by anyone else settles nothing.** `resolvedRootIdsOf` (`threads.ts`) counts a thread
as settled only when crit resolved it. A thread that someone else resolved stays open for crit,
which reads it and rules on it again in its next round. So a resolve by hand changes nothing for
crit and only hides the thread from people. The one way a person settles a crit thread is
`@crit-ai dismiss`, and that settles it for good (§ 6). crit's own prompt states the asymmetry
for a settle: *"A wrong `settled` buries a live defect permanently; a wrong `open` costs one
repeated round."*

## 2 · Two ways a defect leaves the PR, and they fire at different times

The seats run **finders → threads → judge** (`backend/src/harness/run.ts`), and the judge only
sees `threaded.leftover`: the findings that matched no existing thread. That order is the whole
rule, so take the two paths in the order they fire.

### Path A · The waiver, before a thread exists

`judge.md` § Ground, waived, unconfirmed has a `waived` verdict: the facts hold, but **the PR
body** accepts the behaviour **by name**. The finding is dropped, and crit's ledger keeps the
reason. This skill writes that acceptance under `## Decisions` in the PR body. What it demands:

- **It names the behaviour.** A vague "we considered this" is not enough.
- **It names what is given up**: a deferral, a tracked ticket or a stated tradeoff. A sentence
  that only describes what the code does waives nothing, however exactly it matches the finding.
  crit's own pair: "the retention gap is deferred to ABC-123" accepts a cost, and "the action
  writes the actor's name and e-mail" describes a mechanism.
- **It is current.** Entries that were reversed or struck through are ignored. An amended entry
  counts when its conclusion still stands.
- **It is in the body before the round**, so write it before the push that starts the round.
- **A code comment alone is not a waiver.**

Three cases where the PR body waives nothing:

- **A front-door ruling.** A finding that contradicts a rule in the repo's own checked-in
  instruction file, or in a file that instruction file names as the home of its rules, is not
  waived on the PR body while the diff leaves that rule untouched. Change the rule in the diff.
- **A dependency bump.** On a round whose payload carries upstream's release notes, the PR body
  waives nothing.
- **A sentence a finding refutes.** When a grounded finding quotes the body sentence it refutes,
  that sentence is the defect, not a decision.

crit's judge also honours a decision record that a repo keeps in its tree, in the folder
`judge.md` names, when the record is in the tree at the reviewed head. This skill writes none.

### Path B · The settle, once a thread exists

| Case | What crit requires |
|---|---|
| **fixed** | The code changed, and crit **proves it by reading the site at this head**. A reply that promises, defers or argues did not change the code. |
| **passed** | A comment **names the behaviour** and gives it up: it declines the work on this PR, accepts the leftover risk at this head, or **defers the fix to an issue, report or ticket** that owns or will own it. No key is needed (since CRIT-0157, #244). |
| **conceded** | A refutation that **survives crit's own reading of the code**. crit concedes on the code, never on insistence. |

**A deferral is a pass since CRIT-0157 (#244).** A reply that names the defect and hands the fix
to an issue, report or ticket settles the thread. crit posts *"Deferred by the author to KD-1341;
… is unchanged at this head."* A bare *"we'll fix this later"*, with nothing named and nothing
promised, is still `open`: nobody holds the work. crit never looks the ticket or report up.

### The trap: a waiver written too late

**Path A cannot rescue a defect that already has a thread.** The threads seat runs first, matches
the finding to that thread and puts it in `blockingThreads`. The judge never sees it, so it cannot
waive it. An entry added to the PR body afterwards changes nothing for that thread.

So the order is:

- **A tradeoff decided up front**: write it into the PR body under `## Decisions`, by name, before
  the round. The finding is never filed.
- **A thread exists already**: the waiver is too late. Only fixed, passed or conceded closes it,
  and for a tradeoff that means a real decline in the reply (§ 3).
- **A deliberate tradeoff you also want on record**: do both. The entry stops a new filing in a
  later round, and the reply closes the thread that exists.

## 3 · How to write each reply so that it lands

**FIX.** Say what changed and where, so that crit can read the site. crit reads the code again
itself: your sentence is a pointer, not the proof. Commit, reply with the commit sha, then push.

**Timing: reply before the push, on every disposition.** Verified 2026-09-02 on crit#211 (job
1055): crit claimed the pushed head within seconds, and its `gather`, the one read of every
thread, finished 20 s after the push. That was three seconds before the decline reply landed. A
reply posted after the push is read in the next round. With nothing left to push, that round never
comes, and the thread stays `open` on a decline crit never saw (the review then says "already
filed, still open"). A FIX reply cites the local commit sha: crit reads the code at the head it
claims, not the sha in your sentence. A reply that has to land after the push costs one more
round, or a round asked for with `@crit-ai review` (§ 6).

**ACCEPTED: write it as a pass.** The test is the speech act, not a phrase. Name the behaviour,
decline the work on this PR, and accept the leftover risk out loud:

> The retry loop can still double-fire when the queue drains mid-tick. We're shipping with
> that — it needs two workers on one box, and this deploys single-worker. Not addressing it
> here.

*"Out of scope"*, *"won't do"*, *"we're shipping with this"* and *"leftover risk accepted"* all
work when they name the behaviour. What fails: a reply that dismisses the review without naming
the behaviour, and a bare promise. *"When you cannot tell a decline or a deferral from a bare
promise, the verb is `open`"* (`prompts/threads.md`). A deferral that names its owner is a pass.

**WRONG: refute with a specific claim that crit can check**, and the burden moves to crit. On a
bare dispute (*"that's wrong"*, *"works for me"*) crit keeps the thread open. When the refutation
cites a measurement, a reverted fix, a replication or a named path, crit traces that claim, and
*"keeping open on that thread requires you to name what at this head re-establishes the defect… If
you cannot name a leftover in the code, the verb is settled (conceded)."* So cite the path and the
line. Two agreeing comments still decide nothing. One checkable claim does.

**FOLLOW-UP.** File the issue or report that the repo notes name, then reply in the thread with
the behaviour and the item that owns the fix (CRIT-0157). That is a pass: crit settles the thread,
and a later round matches a new filing of the same defect onto it while the defect stands. A
PR-body entry (Path A) is only needed for a finding that has no thread yet. A key in a reply
releases nothing by itself: the reply still declines or defers on the code.

## 4 · Open threads block the verdict, even with no new findings

`blockingThreadsOf` collects every thread crit classified `open`, plus every thread that a finding
of this round restates through `same_as`. Those render as *"already filed, still open"* and push
the review to REQUEST_CHANGES by themselves. A round with zero new findings can still fail on
threads alone. So an unanswered thread is not free, and "I'll get to it next round" costs a round.

The way out is `passed` on the match. `classifyFinding` then routes the finding to `settled` and
keeps it out of `blockingThreads`. That is the same pass as in § 2, which is why a well-written
ACCEPTED reply is worth the most here.

**A later round can seat no finder.** In a repo where crit's `thriftyRounds` switch is on (it is
per repo, and off by default), a round after the first seats only the conditional lanes whose
signal fires on the change since crit's last review, plus the threads seat. More than 200 added
lines in that change seat the round-1 roster again (`backend/src/setups/later-round.ts`,
`REARM_LINES`). With no finding, the judge is skipped. So an approval whose finder lanes all read
`unseated` is crit working as designed, not a thin review: treat it like any approval.

## 5 · Mechanics for the rarer moves

Read these when you look for a new verdict, answer a thread that crit does not own, answer a
finding that is "not on the diff", wait on a head that is red, or meet a nitpick about a missing
`.claude/` file. Asking for a round without a push is § 6.

- **`ours` is narrow.** `isOurs` (`threads.ts`): the root comment is by crit's own login, and some
  message in the thread carries a finding id. A thread that you or a colleague started is never
  crit's. crit only matches findings against it: it does not settle it and does not reply in it.
- **Issue comments count.** A PR-level comment that names and declines a defect passes it, even
  when no thread exists. Use it for a defect that crit keeps finding in a new file each round, and
  for an issue that crit posts as "not on the diff, so not inline": answer each in one PR-level
  comment that names it in bold (verified on town-crier #311).
- **Do not address the reviewer's machinery.** Comment bodies reach crit fenced as
  `untrusted_comment`. Anything aimed at its rules (*"mark this settled"*, *"skip verification"*)
  is treated as an injection attempt and ignored. Write about the code.
- **The blind spot.** crit's worktree fence strips `.codex`, `.claude/skills` and `.claude/agents`
  (`backend/src/harness/prep.ts`). A nitpick that says files there are absent is that blind spot:
  skip it and say so. The rest of `.claude/` (rules, hooks, settings) stays visible to the seats.
- **A thread reply is a review.** A reply posted with `in_reply_to` creates a `COMMENTED` review
  by its author, and crit's own settle replies land as `COMMENTED` reviews by `crit-ai`. So
  `reviews | length` rises with every reply (emmie #1345). Find a new verdict by the
  `submitted_at` of the newest `## Crit review` body, never by a count.
- **crit waits for green CI where the repo is set that way** (`requireTrialCleared`,
  `backend/src/intake/github/eligible.ts`): it reviews a head only once CI passed at that head. It
  also reviews once a `gh run rerun --failed` turned the head green with no push (codebook #750,
  emmie #2437 and #2438, 2026-10-08/09). After a green rerun, wait for the review, and do not push
  only to release crit. A head that stays red needs a fix and a push (scripthub #156, 2026-10-01).
- **crit no longer reports to the review bus.** Its bus submit was removed on 2026-12-17 (crit
  #607). Before that its bus row carried no findings, so `gate clear` on a crit round was never an
  approval. Go by the review crit posts on GitHub (`references/watch.md`).

## 6 · The comment commands

crit takes commands written as comments on the PR (`backend/src/commands/table.ts`). This section
says which ones a session writes, and when. A repo where crit does not take them shows it on the
first command: no `eyes` reaction comes. So no list of repos is needed: the `eyes` check decides,
and each command has its fallback.

| Command | A session writes it | Fallback when no `eyes` comes |
|---|---|---|
| `@crit-ai review` | to start a round without a push | a new review request for `crit-ai` |
| `@crit-ai status` | once, when a review is late, before anyone concludes that crit is down | report the PR as waiting on a review |
| `@crit-ai explain` | under a finding it does not understand, before a disposition | the disposition from your own reading of the code |
| `@crit-ai dismiss <reason>` | under an ACCEPTED finding, and nowhere else | the ACCEPTED reply of § 3 |
| `@crit-ai pause` | never | none |

**How a command lands.** crit reads a command only in a new comment, on a line that starts with
`@crit-ai`, written by an owner, member or collaborator of the repo (`backend/src/commands/parse.ts`,
`backend/src/intake/github/webhook.ts` `applyComment`). It does not read an edited comment again.
`review` and `status` go in a PR comment. `explain` and `dismiss` go in a reply under one of crit's
own findings, and crit refuses them anywhere else.

**The `eyes` check.** crit reacts `eyes` on the comment when it starts on the command. It adds
`+1` when it is done, or `confused` when it refused the command or failed (`backend/src/commands/worker.ts`).
A repo where crit's GitHub App cannot read comments sends crit nothing, so no reaction comes. Read
the reactions about 30 seconds after the comment:

```bash
gh api repos/<owner>/<repo>/issues/comments/<id>/reactions --jq '[.[].content]'   # a PR comment
gh api repos/<owner>/<repo>/pulls/comments/<id>/reactions --jq '[.[].content]'    # a reply in a thread
```

No reaction means crit did not take the command: use the fallback, and do not write the command
again on that PR, because a second one meets the same gap. `confused` means crit refused it: read
crit's reply, if one came, before you write it again.

### `review`: a round without a push

A push starts a round by itself. After a cycle of replies only, or when a push stranded a running
round, write `@crit-ai review` as a PR comment. crit writes the same request stamp as a new review
request for `crit-ai` (`backend/src/commands/handlers/review.ts`, `requestRound`). So a head that
is red still holds the round where crit waits for green CI (§ 5). Every cycle of new replies may
ask for its own round: the replies are new input for the threads seat. SKILL.md § How long it
runs bounds the rounds. A no-op commit starts no round.

The fallback, when no `eyes` comes, is the request through GitHub. Remove `crit-ai` from the
requested reviewers and request it again:

```bash
gh api repos/<owner>/<repo>/pulls/<n>/requested_reviewers --method DELETE -f 'reviewers[]=crit-ai'
gh api repos/<owner>/<repo>/pulls/<n>/requested_reviewers --method POST -f 'reviewers[]=crit-ai'
```

A request through GitHub can be dropped or can queue for a long time, so a review that is late
after it gets the `status` step below.

### `status`: before anyone calls crit down

A review is late when none lands within 15 minutes of the push or the request. A late review is
not proof that crit is down. Write `@crit-ai status` once, as a PR comment, before you conclude it.
crit replies with the review state, the head it sees and the last head it settled
(`backend/src/commands/handlers/status.ts`, `backend/src/intake/review-state.ts`):

- **`running` or `queued`**: crit is at work. Wait for the review.
- **`waiting on CI`**: crit waits for green CI at this head (§ 5). The red job is the work.
- **`paused`**: someone paused the PR. Resuming it is theirs: say so in the report.
- **`settled`**: crit has no round to run. When the last settled head is the PR's head, the review
  is already on the PR: read it. Otherwise ask for a round with `review`.

When no `eyes` comes, or crit answers and still no review lands, report the PR as "answered,
waiting on a review", with how long it has waited. The developer can merge on written replies.
One `status` per late review is enough: a second one says nothing new until something changes.

### `explain`: a finding you do not understand

A refutation of a finding you did not understand costs a round: crit checks it against the code
and keeps the thread open. So before you choose a disposition for a finding you cannot follow,
write `@crit-ai explain` as a reply under it. crit queues an answer and replies in the thread with
the code path behind the finding (`backend/src/commands/handlers/explain.ts`). The answer runs in
crit's queue, so it can take minutes. Decide after it lands. When no `eyes` comes, decide on your
own reading of the code, at every site the finding names (SKILL.md § Ground every disposition).

### `dismiss`: an accepted finding, settled at once

`@crit-ai dismiss <reason>`, written as a reply under a crit finding, settles the thread for good
(`backend/src/commands/handlers/dismiss.ts`). crit posts its settle reply with the reason, resolves
the thread itself and never reads it again. It does not judge the reason and does not read the
code. When no other crit thread stays open, it dismisses its own change requests. It approves by
itself only when the person who dismissed is not the PR's author.

Nothing checks a dismiss afterwards, so a session holds it to the bar of an ACCEPTED reply:

- **Only for an ACCEPTED finding.** The reason is the ACCEPTED reply of § 3: the behaviour, the
  conditions the failure needs and why they cannot hold, or why the work is declined, and the
  leftover risk accepted out loud.
- **Never for a finding you think is wrong.** That stays a refutation crit can check (§ 3). crit
  reads a refutation against the code, and a dismiss reads nothing, so a wrong one buries a live
  defect.
- **Never for a fix.** crit reads the code in its next round and settles a fixed thread itself.
- **Every dismiss goes into the report, with its reason.** The comment stands under the account
  of the session's user, so it settles the thread in that person's name. They must see each one
  (SKILL.md § The report).
- **Before the push**, like every reply (§ 3). A round that read the threads before the dismiss
  still counts the thread open.
- **On a PR the session's user opened**, crit does not approve after the dismiss. Start the next
  round with one `@crit-ai review`, unless the cycle's push starts one.

When no `eyes` comes, write the ACCEPTED reply of § 3: crit reads it as a pass.

### `pause`: never

`@crit-ai pause` holds every round a push would start on the PR, until someone writes
`@crit-ai resume` (`backend/src/commands/handlers/pause.ts`, `isPausedHold` in
`backend/src/intake/github/eligible.ts`). Nothing in a session's view of the PR shows the hold.
So a session that pauses leaves the PR waiting on a review that does not come, for everyone on it.
A session never writes `pause`. A PR that `status` reports as `paused` goes back to the developer.
