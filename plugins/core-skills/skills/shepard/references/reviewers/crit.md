# crit: the reviewer's contract

crit is the reviewer in every repo this skill runs in. This file says how crit reads a PR and its
threads, and so how a reply lands. What differs per repo (the review state crit submits, the merge
signal, the board) is in the repo notes.

Everything here was read in crit's own code, with the file named so that it can be checked again
when crit changes: `backend/src/harness/threads.ts` and `prompts/threads.md`,
`backend/src/harness/judge.ts` and `prompts/judge.md`, `backend/src/delivery/render.ts`. When crit
changes how it reads threads, what settles one or what it posts, update this file here and in
every copy of this skill.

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
the reply (SKILL.md § Four rules that never break).

**A resolve by anyone else settles nothing.** `resolvedRootIdsOf` (`threads.ts`) counts a thread
as settled only when crit resolved it. Since 2026-12-04 a thread that a developer resolved stays
open for crit, which reads it and rules on it again. Before that date a resolve by anyone marked
the thread settled, and crit never read it again. So a resolve by hand either changes nothing for
crit and hides the thread from people, or buries the finding. crit's own prompt states the
asymmetry for a settle: *"A wrong `settled` buries a live defect permanently; a wrong `open` costs
one repeated round."*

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
round, or a round asked for by hand (§ 5).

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

Read these when you ask for a round without a push, look for a new verdict, answer a thread that
crit does not own, answer a finding that is "not on the diff", or meet a nitpick about a missing
`.claude/` file.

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
- **A round without a push: ask once.** A push starts a round by itself. After a round of replies
  only, or where a push stranded a running round, ask for one. crit's command table lists a PR
  comment `@crit-ai review` for this ("Review the pull request again",
  `backend/src/commands/table.ts`, since 2026-12-18). No session of this skill has measured it
  yet. The older way is a new review request for `crit-ai` through GitHub's requested-reviewers
  API. That way is measured: at a head crit had already reviewed, a new request started a round
  on kendo #2791 (approved 34 s later, 2026-10-10) and was dropped on #2368 and #2377, which sat
  over an hour (CRIT-0244). A request that fires can still queue for 46 minutes (kendo #2254). A
  real commit starts a round, and a no-op commit does not.
- **Once is the limit.** When the round you asked for again brings only new edges on unchanged
  code, answer them and hand the PR to the developer to merge on the written replies. Measured
  2026-11-26 on one PR: four rounds asked for after replies each found one or two new edges, in
  about 50 minutes. When no review lands within 15 minutes of the request, report "answered,
  waiting on a merge decision": the developer can merge on a written refutation (kendo #2377).
- **The other commands are the developer's.** `@crit-ai pause`, `resume` and `dismiss <reason>`
  change what crit reviews or settle a thread. A session does not give them.
- **crit no longer reports to the review bus.** Its bus submit was removed on 2026-12-17 (crit
  #607). Before that its bus row carried no findings, so `gate clear` on a crit round was never an
  approval. Go by the review crit posts on GitHub (`references/watch.md`).
