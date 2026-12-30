#!/usr/bin/env bash
# pr-watch.sh — live watch on ONE pull request. Built for /shepard's Monitor tool:
# every stdout line becomes one chat notification, so past one line on the first
# tick saying where the PR stands, the script prints ONLY changes, never a running status.
#
# Each tick reads GitHub: PR state, head SHA, per-job check rollup, whether the head's
# workflow runs have finished, reviews, comments, decision.
#
# Usage:
#   pr-watch.sh                    PR for the current branch
#   pr-watch.sh 708                explicit PR number
#   pr-watch.sh some-branch        explicit head branch
#   pr-watch.sh --interval 60      seconds between ticks (default 30)
#   pr-watch.sh --heartbeat 30     minutes between "still alive" lines (0 = off)
#   pr-watch.sh --once             one tick, print the snapshot, exit
#
# Exit codes:
#   0  the PR reached a terminal state (MERGED or CLOSED) — the watch is done
#   3  setup failure, said on stdout: no PR, gh failed, missing dependency, bad flag value
set -uo pipefail

# Setup failures speak on stdout too: Monitor surfaces only stdout, so a
# stderr-only exit here would look like an armed, quiet watch.
die() { echo "[end] setup failed: $1 — watch never started"; exit 3; }

command -v gh   >/dev/null || die "gh CLI required"
command -v jq   >/dev/null || die "jq required"

INTERVAL=30
HEARTBEAT_MIN=30
ONCE=0
TARGET=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    # Whole numbers only: a value `sleep` rejects makes it return at once, and the loop
    # would then poll GitHub with no pause.
    --interval)  [[ "${2:-}" =~ ^[0-9]+$ ]] || die "--interval needs seconds"
                 INTERVAL="$2"; shift ;;
    --heartbeat) [[ "${2:-}" =~ ^[0-9]+$ ]] || die "--heartbeat needs minutes"
                 HEARTBEAT_MIN="$2"; shift ;;
    --once)      ONCE=1 ;;
    -*)          die "unknown flag '$1'" ;;
    *)           TARGET="$1" ;;
  esac
  shift
done

# ---------------------------------------------------------------- resolve the PR

if [[ -z "$TARGET" ]]; then
  TARGET=$(git branch --show-current 2>/dev/null) || true
  [[ -z "$TARGET" ]] && die "no PR/branch argument and not on a branch"
fi

# A gh that failed (expired auth, no network, not a GitHub checkout) is not "no PR": saying
# "no PR found" sends the reader looking for a PR that exists. gh's own reason is kept.
resolve_err=$(mktemp)
if [[ "$TARGET" =~ ^[0-9]+$ ]]; then
  pr_json=$(gh pr view "$TARGET" --json number,title 2>"$resolve_err")
else
  pr_json=$(gh pr list --head "$TARGET" --json number,title --jq '.[0]' 2>"$resolve_err")
fi
resolve_rc=$?
resolve_why=$(tail -n 1 "$resolve_err" 2>/dev/null); resolve_why=${resolve_why%$'\r'}
rm -f "$resolve_err"
if [[ $resolve_rc -ne 0 && ! ( "$TARGET" =~ ^[0-9]+$ && "$resolve_why" == *"Could not resolve to a PullRequest"* ) ]]; then
  die "gh could not look up '$TARGET'${resolve_why:+ (${resolve_why})}"
fi
[[ -z "${pr_json:-}" || "$pr_json" == "null" ]] && die "no PR found for '$TARGET'"

PR_NUMBER=$(jq -r .number <<<"$pr_json")
PR_TITLE=$(jq -r .title <<<"$pr_json")

# --------------------------------------------------------------------- snapshots

# One compact JSON object with stable keys.
#
# `gh`'s stderr is kept so a --once run can say *why* GitHub was unreadable
# instead of exiting 3 with an empty stdout.
GH_ERR=$(mktemp)

gh_snapshot() {
  local raw sha runs_active base required
  raw=$(gh pr view "$PR_NUMBER" --json state,headRefOid,baseRefName,statusCheckRollup,reviews,comments,reviewDecision 2>"$GH_ERR") || return 1
  [[ -z "$raw" ]] && return 1
  # The rollup lists a job only once it is queued, so a gate job that `needs:` every other
  # lane (emmie's `CI Gate` and `ci-passed`, kendo's `ci-passed`) is ABSENT, not pending,
  # until the last lane finishes. In that window every listed check is complete and the
  # rollup alone reads GREEN before the gate has run (emmie #1776). The workflow run stays
  # in progress until its gate finishes, so an unfinished run on this head keeps the state
  # PENDING. A listing gh cannot produce degrades to the rollup alone: one failed call
  # must not pin the watch at PENDING, and the rollup is what this watch read before.
  sha=$(jq -r '.headRefOid // ""' <<<"$raw" 2>/dev/null)
  runs_active=""
  if [[ -n "$sha" ]]; then
    runs_active=$(gh run list --commit "$sha" --json status --limit 100 \
      --jq '[.[] | select(.status != "completed")] | length' 2>/dev/null) || runs_active=""
    runs_active=${runs_active%$'\r'}
  fi
  [[ "$runs_active" =~ ^[0-9]+$ ]] || runs_active=null
  # The rollup lists only checks that EXIST, and a check that never runs is never red: an
  # always-green placeholder (emmie's stacked-PR `ci-passed`) or a PR whose base-filtered CI
  # never fires reads GREEN with the required gate nowhere in sight. The base branch's
  # rulesets name what a merge needs; one of those missing from the rollup is not green.
  # Read per tick because a stacked PR is retargeted when its parent merges. Classic branch
  # protection is not readable without admin, so a repo that uses only that goes unchecked,
  # and an unreadable ruleset degrades to the rollup alone, as the run listing does.
  base=$(jq -r '.baseRefName // ""' <<<"$raw" 2>/dev/null)
  required=""
  if [[ -n "$base" ]]; then
    required=$(gh api "repos/{owner}/{repo}/rules/branches/$base" \
      --jq '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context] | unique' 2>/dev/null) || required=""
    required=${required%$'\r'}
  fi
  [[ "$required" == \[* ]] || required=null
  jq -c --argjson runs "$runs_active" --argjson required "$required" '
    ([.statusCheckRollup[]?
      | {n: (.name // .context // "?"), c: (.conclusion // .state // ""), s: (.status // "COMPLETED"),
         # Which workflow the check belongs to, or "" for one an APP posted directly
         # through the Checks API. `ci_attn` is the only consumer; see its comment.
         w: (.workflowName // "")}
      # A CheckRun in flight carries its state in .status and serialises conclusion
      # as "", which `//` does not fall through — bucket on status first so a
      # re-running red job counts as pending, never as nothing.
      | .c = (if .s != "COMPLETED" or .c == "" then "PENDING" else .c end)]) as $checks
    | {
        pr_state:   (.state // "?"),
        head:       ((.headRefOid // "") | .[0:8]),
        decision:   (if ((.reviewDecision // "") == "") then "NONE" else .reviewDecision end),
        reviews:    ((.reviews // []) | length),
        comments:   ((.comments // []) | length),
        ci_fail:    ([$checks[] | select(.c == "FAILURE" or .c == "TIMED_OUT" or .c == "CANCELLED" or .c == "ERROR" or .c == "ACTION_REQUIRED" or .c == "STARTUP_FAILURE") | .n] | sort | join(",")),
        ci_pending: ([$checks[] | select(.c == "PENDING" or .c == "IN_PROGRESS" or .c == "QUEUED" or .c == "EXPECTED")] | length),
        ci_pass:    ([$checks[] | select(.c == "SUCCESS")] | length),
        # NEUTRAL and STALE fall into none of the three buckets above — a completed
        # check with one of these conclusions is neither a failure nor a pass. Left
        # uncounted, it vanishes: with a passing sibling, ci_pass alone still selects
        # GREEN, reporting a check whose result does not apply to this commit (STALE)
        # or never reached a verdict (NEUTRAL) as clean.
        #
        # SKIPPED is deliberately NOT here. A repo that gates its matrix behind a
        # detect-changes job skips ten lanes on an ordinary PR (kendo #2209: 11,
        # emmie #1386: 10, measured 2026-09-13), so counting it made every such PR
        # ATTN and none ever green. A repo whose rollup requires every lane to report
        # (lokalekeuze) turns a skipped lane into a red rollup, which is RED here
        # already. ci-failures.sh lists each skipped job by name, which is where the
        # skill reads CI first.
        #
        # WORKFLOW LANES ONLY (`.w != ""`). A check an APP posts through the Checks
        # API carries no workflowName, and an app that renders information rather
        # than judging it has NO verdict to reach: the kendo tracker card is NEUTRAL
        # on every linked PR forever. Counted, it made ATTN permanent, and the only
        # ATTN anyone would ever see was the harmless one. A never-firing gate and an
        # always-firing one fail the same way. (lokalekeuze)
        ci_attn:    ([$checks[] | select((.c == "NEUTRAL" or .c == "STALE") and .w != "") | .n] | sort | join(",")),
        # Workflow runs on this head that have not completed; null when gh could not list
        # them. See the comment above the call.
        runs_active: $runs,
        # Checks the base branch requires that the rollup does not list; "" when none are
        # required or the rulesets could not be read. See the comment above the call.
        ci_missing: (if $required == null then ""
                     else [$required[] as $r | select([$checks[].n] | index($r) | not) | $r] | sort | join(",") end)
      }
    # MISSING sits after PENDING, so a gate that `needs:` every lane and is merely not queued
    # yet stays PENDING while its run is in flight, and after the empty-rollup NONE case, so
    # the tick between a push and its first queued check does not claim the gate is lost.
    | .ci_state = (if .ci_fail != "" then "RED" elif .ci_pending > 0 or (.runs_active // 0) > 0 then "PENDING"
                   elif ($checks | length) == 0 then "NONE"
                   elif .ci_missing != "" then "MISSING"
                   elif .ci_attn != "" then "ATTN" elif .ci_pass > 0 then "GREEN" else "NONE" end)' <<<"$raw" 2>/dev/null
}

# ------------------------------------------------------------------ change lines

# Snapshot fields live in plain indexed arrays, one fixed slot per field, so the watch runs
# on bash 3.2 — the /bin/bash every stock macOS ships, and the one `#!/usr/bin/env bash`
# finds there. It used `declare -A`, which 3.2 rejects: the arrays came out indexed, the
# first string subscript was evaluated as an unset variable, and under `set -u` the watch
# died on its first tick as "[end] … stopped (signal or timeout)" — armed, then gone.
# `cur[K_head]` reads slot $K_head: a subscript of an indexed array is arithmetic, and a
# name in arithmetic reads that variable. A field missing from FIELDS is dropped at load,
# never guessed at; the test suite pins that every field the snapshots emit is listed.
FIELDS=(pr_state head decision reviews comments ci_fail ci_pending ci_pass ci_attn
        runs_active ci_missing ci_state)
for i in "${!FIELDS[@]}"; do printf -v "K_${FIELDS[i]}" '%d' "$i"; done
prev=()
cur=()

load_into_cur() {
  local json="$1" k v slot n=0
  while IFS=$'\t' read -r k v; do
    v=${v%$'\r'}
    [[ "$k" =~ ^[a-z_]+$ ]] || continue
    slot="K_$k"
    [[ -n "${!slot-}" ]] || continue
    cur[${!slot}]="$v"
    n=$((n + 1))
  done < <(jq -r 'to_entries[] | [.key, (.value | tostring)] | @tsv' <<<"$json" 2>/dev/null)
  # A jq that produced nothing must not read as "every field cleared" — the
  # ci-failures.sh lesson: a silently empty producer is how a watcher goes blind
  # while still looking alive.
  [[ $n -gt 0 ]]
}

changed() { [[ "${prev[K_$1]-}" != "${cur[K_$1]-}" ]]; }
was()     { echo "${prev[K_$1]-—}"; }
now()     { echo "${cur[K_$1]-—}"; }

emit_changes() {
  # One line per CI state change, not per job: a red set that changes, a red job sent
  # back to the queue, and the whole rollup going green. Jobs finishing one by one inside
  # PENDING say nothing. Bucketing an in-flight check as PENDING empties ci_fail while the
  # job is still red, so an emptied ci_fail alone must never print "cleared".
  if changed ci_fail || changed ci_attn || changed ci_missing || changed ci_state; then
    case "${cur[K_ci_state]-}" in
      RED)     echo "[ci]  FAILING: ${cur[K_ci_fail]}  (pass ${cur[K_ci_pass]-?} · pending ${cur[K_ci_pending]-?})" ;;
      PENDING) [[ -n "${prev[K_ci_fail]-}" ]] && echo "[ci]  red checks re-running, not green yet (pass ${cur[K_ci_pass]-?} · pending ${cur[K_ci_pending]-?})" ;;
      MISSING) echo "[ci]  required check(s) never reported: ${cur[K_ci_missing]} — the base requires them and no run on this head is left to produce them  (pass ${cur[K_ci_pass]-?})" ;;
      # Never green while a lane is neutral or stale — a stale required check does
      # not satisfy branch protection even with every sibling passing, and a neutral
      # lane never reached a verdict at all.
      ATTN)    echo "[ci]  needs attention (neutral/stale): ${cur[K_ci_attn]}  (pass ${cur[K_ci_pass]-?})" ;;
      GREEN)   echo "[ci]  all checks green (pass ${cur[K_ci_pass]-?})" ;;
      NONE)    echo "[ci]  no checks reported yet" ;;
    esac
  fi
  changed head     && [[ -n "${prev[K_head]-}" ]] && echo "[pr]  head moved $(was head) -> $(now head)"

  changed decision && echo "[pr]  review decision $(was decision) -> $(now decision)"
  if changed reviews && [[ "${cur[K_reviews]-0}" -gt "${prev[K_reviews]-0}" ]]; then
    echo "[pr]  +$(( ${cur[K_reviews]-0} - ${prev[K_reviews]-0} )) GitHub review(s)"
  fi
  if changed comments && [[ "${cur[K_comments]-0}" -gt "${prev[K_comments]-0}" ]]; then
    echo "[pr]  +$(( ${cur[K_comments]-0} - ${prev[K_comments]-0} )) comment(s)"
  fi
}

# ---------------------------------------------------------------------- the loop

fail_streak=0
last_heartbeat=$SECONDS
ended=""

on_exit() {
  rm -f "$GH_ERR"
  # Silence must never be the only report. Any end — killed, crashed, terminal —
  # says so on stdout, so a dead watch is distinguishable from a quiet PR.
  [[ -n "$ended" ]] && return
  echo "[end] watch on PR #${PR_NUMBER} stopped (signal or timeout) — not a PR outcome"
}
trap on_exit EXIT

echo "[watch] PR #${PR_NUMBER} — ${PR_TITLE}"
echo "[watch] github · every ${INTERVAL}s · reporting changes only"

while true; do
  gh_json=$(gh_snapshot) || gh_json=""

  if [[ -z "$gh_json" ]]; then
    fail_streak=$((fail_streak + 1))
    gh_why=$(tail -n 1 "$GH_ERR" 2>/dev/null)
    # --once has no later tick to speak on, so it says why here rather than exiting
    # 3 with nothing on stdout.
    if [[ $ONCE -eq 1 ]]; then
      echo "[warn] GitHub unreadable — nothing to report${gh_why:+ (${gh_why})}"
      ended=once; exit 3
    fi
    # 3 in a row is roughly a minute and a half at the default interval — past
    # any single flaky call, and worth a line before the quiet is mistaken for calm.
    if [[ $fail_streak -eq 3 || $((fail_streak % 20)) -eq 0 ]]; then
      echo "[warn] GitHub unreadable for ${fail_streak} ticks — still retrying, treat this watch as blind${gh_why:+ (${gh_why})}"
    fi
    sleep "$INTERVAL"; continue
  fi

  cur=()
  if ! load_into_cur "$gh_json"; then
    fail_streak=$((fail_streak + 1))
    echo "[warn] snapshot could not be parsed — skipping this tick"
    [[ $ONCE -eq 1 ]] && { ended=once; exit 3; }
    sleep "$INTERVAL"; continue
  fi
  fail_streak=0

  if [[ $ONCE -eq 1 ]]; then
    echo "$gh_json"
    ended=once; exit 0
  fi

  # The first tick has nothing to compare against, so it states where the PR stands once.
  # Without it an armed watch on a PR that is already pending, red or missing its gate says
  # nothing until the state next moves, which reads exactly like a PR with no news.
  if [[ ${#prev[@]} -gt 0 ]]; then
    emit_changes
  else
    now_ci="${cur[K_ci_state]-?}"
    case "$now_ci" in
      RED)     now_ci+=": ${cur[K_ci_fail]-}" ;;
      MISSING) now_ci+=": ${cur[K_ci_missing]-} never reported" ;;
      ATTN)    now_ci+=": ${cur[K_ci_attn]-}" ;;
    esac
    echo "[watch] now: ci ${now_ci} (pass ${cur[K_ci_pass]-?} · pending ${cur[K_ci_pending]-?}) · head ${cur[K_head]-?} · review ${cur[K_decision]-?}"
  fi

  case "${cur[K_pr_state]-}" in
    MERGED) echo "[end] PR #${PR_NUMBER} MERGED — watch ends"; ended=terminal; exit 0 ;;
    CLOSED) echo "[end] PR #${PR_NUMBER} CLOSED — watch ends"; ended=terminal; exit 0 ;;
  esac

  if [[ "$HEARTBEAT_MIN" -gt 0 && $((SECONDS - last_heartbeat)) -ge $((HEARTBEAT_MIN * 60)) ]]; then
    echo "[hb]  alive · ci fail:'${cur[K_ci_fail]-}' pending:${cur[K_ci_pending]-?}"
    last_heartbeat=$SECONDS
  fi

  for k in "${!cur[@]}"; do prev[$k]="${cur[$k]}"; done
  sleep "$INTERVAL"
done
