#!/usr/bin/env bash
#
# Tests for cut.sh.
#
# Each block pins one thing cut.sh exists to get right, because doing the cut by
# hand gets it wrong without an error:
#
#   - The base is the FETCHED integration branch. A branch cut from a stale
#     origin/<base> starts behind and nothing says so.
#   - A new branch has no upstream. Cut from origin/<base>, it tracks
#     origin/<base> by default, and a plain `git push` can then land on the
#     integration branch. The fixture sets branch.autoSetupMerge=always, the
#     setting under which every start point is tracked.
#   - A resumed branch keeps its own upstream, and --base does not move it.
#   - The integration branch comes from .claude/project-context.md first, then
#     origin/development, origin/develop, the remote's default branch. A field
#     that holds only a comment (the starter template's state) is unset.
#   - Only the primary checkout's gitignored .env* files travel. Not a tracked
#     one, not one under an ignored directory, not one from a nested worktree.
#     An env file the worktree already has is kept, and a write never leaves
#     the worktree through a symlinked directory.
#   - The hand-back names the env KEYS that point at shared state, never a value.
#   - No tracked file changes to make room for a worktree.
#   - A branch is never forced out of the checkout that has it.
#   - --here does the same cut in the current checkout, with no worktree.
#
# Real git throughout: a bare origin, a primary clone, and a second clone that
# moves origin forward. Nothing is installed and no network is used.
#
# No framework by design, matching the other *.test.sh suites. Run it the same
# way:
#
#   bash <skill dir>/scripts/cut.test.sh

set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
subject="$script_dir/cut.sh"

if [ ! -x "$subject" ]; then
    echo "cut.sh not found or not executable at $subject" >&2
    exit 2
fi

passed=0
failed=0

ok() {  # ok <description>
    passed=$((passed + 1))
    printf '  ok    %s\n' "$1"
}

fail() {  # fail <description> [detail]
    failed=$((failed + 1))
    printf '  FAIL  %s\n' "$1"
    if [ $# -gt 1 ]; then
        printf '%s\n' "$2" | sed 's/^/          | /'
    fi
}

check() {  # check <description> <expected-substring> <actual-output>
    if printf '%s' "$3" | grep -qF -- "$2"; then
        ok "$1"
    else
        fail "$1" "expected output containing: $2
got:
$3"
    fi
}

check_absent() {  # check_absent <description> <forbidden-substring> <actual-output>
    if printf '%s' "$3" | grep -qF -- "$2"; then
        fail "$1" "should not contain: $2"
    else
        ok "$1"
    fi
}

check_eq() {  # check_eq <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        ok "$1"
    else
        fail "$1" "expected: $2
actual:   $3"
    fi
}

check_zero() {  # check_zero <description> <exit status>
    if [ "$2" -eq 0 ]; then ok "$1"; else fail "$1" "exit was $2"; fi
}

check_nonzero() {  # check_nonzero <description> <exit status>
    if [ "$2" -ne 0 ]; then ok "$1"; else fail "$1" "exit was 0"; fi
}

# Resolved with `pwd -P`: on macOS $TMPDIR sits under /var, a symlink to
# /private/var, and git reports the resolved form.
tmp=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/worktree-cut.XXXXXX")" && pwd -P)
trap 'rm -rf "$tmp"' EXIT

# --- Fixture helpers -----------------------------------------------------------

identify() {  # identify <checkout>
    git -C "$1" config user.email t@cut.test
    git -C "$1" config user.name "cut test"
}

# make_repo <dir> <default branch> [more branches on origin...]
# Leaves <dir>/origin.git (bare) and <dir>/primary (a clone on the default branch).
make_repo() {
    local dir=$1 default=$2 b
    shift 2
    mkdir -p "$dir"
    git -c init.defaultBranch="$default" init -q "$dir/seed"
    identify "$dir/seed"
    (
        cd "$dir/seed" || exit 2
        printf '.env\n.env.*\n!.env.example\nnode_modules/\n' > .gitignore
        echo "APP_PORT=" > .env.example
        echo "readme" > README
        mkdir -p backend frontend deep/er
        echo '{}' > backend/composer.lock
        echo '{}' > frontend/package-lock.json
        echo '' > deep/er/yarn.lock
        git add .
        git commit -qm init
        for b; do git branch "$b"; done
    )
    git clone -q --bare "$dir/seed" "$dir/origin.git"
    git clone -q "$dir/origin.git" "$dir/primary"
    identify "$dir/primary"
    rm -rf "$dir/seed"
}

# advance <dir> <branch>: one new commit on origin/<branch> that the primary has
# not fetched. Prints the new tip. A branch origin does not have yet is created
# from the default branch.
advance() {
    local dir=$1 branch=$2
    if [ ! -d "$dir/pusher" ]; then
        git clone -q "$dir/origin.git" "$dir/pusher"
        identify "$dir/pusher"
    fi
    (
        cd "$dir/pusher" || exit 2
        git fetch -q origin
        if git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
            git checkout -q -B "$branch" "origin/$branch"
        else
            git checkout -q -B "$branch" origin/HEAD
        fi
        echo "$branch $(date +%s) $RANDOM" >> advance.txt
        git add advance.txt
        git commit -qm "advance $branch"
        git push -q origin "HEAD:refs/heads/$branch"
        git rev-parse HEAD
    )
}

# run <dir> <args...>: runs cut.sh from <dir>; sets $out (stdout and stderr) and $rc.
run() {
    local dir=$1
    shift
    out=$(cd "$dir" && bash "$subject" "$@" 2>&1)
    rc=$?
}

upstream() {  # upstream <checkout>: the current branch's upstream, or "none"
    git -C "$1" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || echo none
}

exclude_count() {  # exclude_count <primary>: lines in info/exclude that ignore the worktree root
    grep -cxF '/.claude/worktrees/' "$1/.git/info/exclude" 2>/dev/null
}

# --- Fixture: origin has main (default) and development --------------------------
# The path holds a space on purpose: every case below runs through it.

r1="$tmp/repo one"
make_repo "$r1" main development
primary="$r1/primary"
git -C "$primary" config branch.autoSetupMerge always

printf 'APP_PORT=8000\nDB_DATABASE=secretdb\nAPI_TOKEN=hunter2\n' > "$primary/.env"
printf 'export REDIS_HOST=10.0.0.9\n' > "$primary/backend/.env"
echo "LOCAL=1" > "$primary/.env.local"
mkdir -p "$primary/node_modules/pkg"
echo "NOT=mine" > "$primary/node_modules/pkg/.env"

echo "cut.sh"

# --- A new branch in a worktree --------------------------------------------------

tip=$(advance "$r1" development)
run "$primary" ABC-0141-fix-thing
wt="$primary/.claude/worktrees/ABC-0141-fix-thing"

check_zero "a new branch: exit 0" "$rc"
check "the hand-back names the worktree path" "Worktree: $wt" "$out"
check_eq "the worktree is on the branch that was asked for" \
    "ABC-0141-fix-thing" "$(git -C "$wt" branch --show-current 2>/dev/null)"
check_eq "the branch starts at the fetched tip of the base, not the stale one" \
    "$tip" "$(git -C "$wt" rev-parse HEAD 2>/dev/null)"
check_eq "a new branch has no upstream, even under branch.autoSetupMerge=always" \
    "none" "$(upstream "$wt")"
check "the hand-back says the branch is new and has no upstream" "(new, no upstream)" "$out"
check "the hand-back names the base and how it was found" "Base:     origin/development at " "$out"
check "a base with no project context file is reported as detected" "(detected)" "$out"

if cmp -s "$primary/.env" "$wt/.env" && cmp -s "$primary/backend/.env" "$wt/backend/.env" &&
   cmp -s "$primary/.env.local" "$wt/.env.local"; then
    ok "every gitignored .env* file of the primary is copied to the same relative path"
else
    fail "every gitignored .env* file of the primary is copied to the same relative path" \
        "$(ls -la "$wt" "$wt/backend" 2>&1)"
fi
if [ -e "$wt/node_modules" ]; then
    fail "an env file under an ignored directory does not travel" "$(ls -R "$wt/node_modules")"
else
    ok "an env file under an ignored directory does not travel"
fi
check "the hand-back lists what was copied" "Env:      copied " "$out"
check "the copied list holds the nested env file" "backend/.env" "$out"

check "a lockfile one level down gets its install command" "(cd backend && composer install)" "$out"
check "a second lockfile gets its own" "(cd frontend && npm install)" "$out"
check_absent "a lockfile two levels down is left out" "yarn install" "$out"

check "the shared-state warning names a port key" "APP_PORT" "$out"
check "the shared-state warning names a database key" "DB_DATABASE" "$out"
check "the shared-state warning names the file a key came from" "backend/.env: REDIS_HOST" "$out"
check_absent "the warning never prints a value" "secretdb" "$out"
check_absent "the warning never prints a value behind export" "10.0.0.9" "$out"
check_absent "a key that points at no shared state is left out" "API_TOKEN" "$out"
check_absent "a secret never reaches the hand-back" "hunter2" "$out"

check_eq "the primary stays clean: the worktree is ignored and no tracked file changed" \
    "" "$(git -C "$primary" status --porcelain)"
check_eq "the worktree root is ignored through info/exclude" "1" "$(exclude_count "$primary")"

# --- A branch name with a slash; the ignore line is written once -----------------

run "$primary" feat/ABC-0007-slash
check_zero "a branch name with a slash: exit 0" "$rc"
check "a slash in the branch name becomes a dash in the folder name" \
    "Worktree: $primary/.claude/worktrees/feat-ABC-0007-slash" "$out"
check_eq "the branch keeps its slash" "feat/ABC-0007-slash" \
    "$(git -C "$primary/.claude/worktrees/feat-ABC-0007-slash" branch --show-current 2>/dev/null)"
check_eq "a second cut does not write the ignore line again" "1" "$(exclude_count "$primary")"

# --- The same branch again: the worktree is reused, its env files are kept --------

echo "OVERRIDE=1" > "$wt/.env"
rm -f "$wt/.env.local"
run "$primary" ABC-0141-fix-thing
check_zero "a branch that already has a worktree: exit 0" "$rc"
check "the existing worktree is handed back" "Worktree: $wt" "$out"
check "the hand-back says it was reused" "already cut, reused" "$out"
check_eq "an env file the worktree already has is not overwritten" \
    "OVERRIDE=1" "$(cat "$wt/.env")"
check "the hand-back names the env file it kept" "kept as they were: " "$out"
if cmp -s "$primary/.env.local" "$wt/.env.local"; then
    ok "an env file the worktree lacks is still copied"
else
    fail "an env file the worktree lacks is still copied"
fi
check_eq "no second folder is made for the same branch" "" \
    "$(find "$primary/.claude/worktrees" -maxdepth 1 -name 'ABC-0141-fix-thing-*')"

# --- A copy never leaves the worktree through a symlinked directory ---------------

mkdir -p "$tmp/external"
rm -rf "$wt/backend"
ln -s "$tmp/external" "$wt/backend"
run "$primary" ABC-0141-fix-thing
check "an env file whose folder resolves outside the worktree is refused" "outside $wt" "$out"
check_nonzero "a refused env copy: exit non-zero" "$rc"
if [ -e "$tmp/external/.env" ]; then
    fail "nothing is written through the symlink" "$(cat "$tmp/external/.env")"
else
    ok "nothing is written through the symlink"
fi
rm -f "$wt/backend"
git -C "$wt" checkout -q -- backend

# --- A path that exists is not reused ----------------------------------------------

mkdir -p "$primary/.claude/worktrees/collide"
echo "somebody's file" > "$primary/.claude/worktrees/collide/notes"
run "$primary" collide
check "an existing folder is left alone and the worktree lands beside it" \
    "Worktree: $primary/.claude/worktrees/collide-2" "$out"
check_eq "the existing folder keeps its content" "somebody's file" \
    "$(cat "$primary/.claude/worktrees/collide/notes")"

# --- Resuming a branch that exists only on origin -----------------------------------

remote_tip=$(advance "$r1" remote-only)
run "$primary" remote-only
check_zero "a branch only on origin: exit 0" "$rc"
check "it is resumed with its own upstream" "(resumed, tracks origin/remote-only)" "$out"
check_eq "it starts at origin's tip of that branch" "$remote_tip" \
    "$(git -C "$primary/.claude/worktrees/remote-only" rev-parse HEAD 2>/dev/null)"
check "the base is reported as not applied" "Base:     not applied" "$out"

# --- Resuming a local branch; --base does not move it --------------------------------

git -C "$primary" branch --no-track local-plain "$tip"
run "$primary" --base main local-plain
check_zero "an existing local branch: exit 0" "$rc"
check "it is resumed as it is" "(resumed, no upstream)" "$out"
check_eq "--base does not move a branch that exists" "$tip" \
    "$(git -C "$primary/.claude/worktrees/local-plain" rev-parse HEAD 2>/dev/null)"

# --- A resumed branch that tracks the integration branch is reported ----------------

git -C "$primary" branch --track by-hand origin/development >/dev/null
run "$primary" by-hand
check "a resumed branch that tracks the integration branch gets a warning" \
    "by-hand tracks origin/development" "$out"
check "the warning carries the command that drops the upstream" "branch --unset-upstream" "$out"
check_eq "the resumed branch is reported, not changed" "origin/development" \
    "$(upstream "$primary/.claude/worktrees/by-hand")"

# --- A branch is never forced out of the checkout that has it -----------------------

run "$primary" main
check "a branch checked out in the primary is refused" "is checked out in the primary checkout" "$out"
check_nonzero "that refusal: exit non-zero" "$rc"
if [ -e "$primary/.claude/worktrees/main" ]; then
    fail "no worktree is made for it"
else
    ok "no worktree is made for it"
fi
check_eq "the primary stays on its branch" "main" "$(git -C "$primary" branch --show-current)"

# --- Run from inside a secondary worktree -------------------------------------------

run "$wt" from-secondary
check "a cut from inside a worktree lands under the primary checkout" \
    "Worktree: $primary/.claude/worktrees/from-secondary" "$out"
if cmp -s "$primary/.env" "$primary/.claude/worktrees/from-secondary/.env"; then
    ok "its env files come from the primary, not from the worktree it ran in"
else
    fail "its env files come from the primary, not from the worktree it ran in" \
        "$(cat "$primary/.claude/worktrees/from-secondary/.env" 2>&1)"
fi
if [ -e "$primary/.claude/worktrees/from-secondary/.claude/worktrees" ]; then
    fail "a nested worktree's files are not read as the primary's env files"
else
    ok "a nested worktree's files are not read as the primary's env files"
fi

# --- --base cuts a new branch from another branch -----------------------------------

run "$primary" --base main from-main
check_zero "--base with a branch origin has: exit 0" "$rc"
check "the hand-back names --base as the source" "(--base)" "$out"
check_eq "the new branch starts at that branch's tip" \
    "$(git -C "$primary" rev-parse origin/main)" \
    "$(git -C "$primary/.claude/worktrees/from-main" rev-parse HEAD 2>/dev/null)"

# --- --here: the same cut in the current checkout -----------------------------------

tip=$(advance "$r1" development)
echo "work in progress" >> "$primary/README"
run "$primary" --here ABC-0200-plain
check_zero "--here with a new branch: exit 0" "$rc"
check "the hand-back names the checkout, not a worktree" "Checkout: $primary" "$out"
check_absent "--here prints no worktree line" "Worktree:" "$out"
check_eq "the current checkout is on the new branch" "ABC-0200-plain" \
    "$(git -C "$primary" branch --show-current)"
check_eq "--here also cuts from the fetched tip" "$tip" "$(git -C "$primary" rev-parse HEAD)"
check_eq "--here also leaves a new branch without an upstream" "none" "$(upstream "$primary")"
check "uncommitted changes that came along are reported" \
    "uncommitted changes came along from main" "$out"
check "the uncommitted change is still there" "work in progress" "$(cat "$primary/README")"
if [ -e "$primary/.claude/worktrees/ABC-0200-plain" ]; then
    fail "--here makes no worktree"
else
    ok "--here makes no worktree"
fi
check_absent "--here copies no env files" "Env:" "$out"
git -C "$primary" checkout -q -- README

run "$primary" --here ABC-0200-plain
check_zero "--here on the branch that is already checked out: exit 0" "$rc"
check "it says so and changes nothing" "already checked out here" "$out"

here_tip=$(advance "$r1" remote-here)
run "$primary" --here remote-here
check "--here resumes a branch that is only on origin" "(resumed, tracks origin/remote-here)" "$out"
check_eq "and checks out origin's tip of it" "$here_tip" "$(git -C "$primary" rev-parse HEAD)"

run "$primary" --here ABC-0141-fix-thing
check "--here refuses a branch that a worktree has checked out" "is checked out at $wt" "$out"
check_nonzero "that refusal: exit non-zero" "$rc"
check_eq "the current checkout stays where it was" "remote-here" \
    "$(git -C "$primary" branch --show-current)"

run "$primary" --here main
check "--here resumes a local branch" "(resumed, tracks origin/main)" "$out"
check_eq "the primary is back on main" "main" "$(git -C "$primary" branch --show-current)"

# --- Arguments ------------------------------------------------------------------------

out=$(cd "$primary" && bash "$subject" 2>&1); rc=$?
check "no branch named is refused with the usage" "Usage: cut.sh" "$out"
check_nonzero "no branch named: exit non-zero" "$rc"

run "$primary" --base
check "--base with its value omitted is refused" "--base needs a branch name" "$out"
check_nonzero "--base with no value: exit non-zero" "$rc"

run "$primary" --base --here swallowed
check "--base given an option is refused" "not a branch name" "$out"
check_nonzero "--base given an option: exit non-zero" "$rc"

run "$primary" --base= empty-base
check "the --base= spelling is validated too" "--base= needs a branch name" "$out"

run "$primary" --base nope not-on-origin
check "a --base that origin does not have is refused" "origin has no branch 'nope'" "$out"
check_nonzero "an unknown --base: exit non-zero" "$rc"

run "$primary" bad..name
check "an invalid branch name is refused" "is not a valid branch name" "$out"

run "$primary" fix the thing
check "a sentence is not a branch name" "one branch per call" "$out"
check_nonzero "two names: exit non-zero" "$rc"

run "$primary" --frobnicate x
check "an unknown option is refused" "unknown option '--frobnicate'" "$out"

for name in swallowed empty-base not-on-origin bad..name fix; do
    if git -C "$primary" show-ref --verify --quiet "refs/heads/$name"; then
        fail "a refused call creates no branch ($name)"
    else
        ok "a refused call creates no branch ($name)"
    fi
done

run "$primary" --help
check_zero "--help: exit 0" "$rc"
check "--help prints the usage" "Usage: cut.sh" "$out"

# --- .claude/project-context.md ---------------------------------------------------------

mkdir -p "$primary/.claude"
context="$primary/.claude/project-context.md"
excluded_before=$(wc -l < "$primary/.git/info/exclude" | tr -d ' ')

cat > "$context" <<'CONTEXT'
---
issue_tracker_skill:   # only a comment
integration_branch: main   # this project integrates on main
worktree_dir: ../wt out/{slug}
---

# Project Context

integration_branch: development
CONTEXT
run "$primary" from-context
check_zero "a project context file: exit 0" "$rc"
check "integration_branch wins over detection, and a trailing comment is not part of it" \
    "Base:     origin/main at " "$out"
check "the hand-back names the file as the source" \
    "(integration_branch in .claude/project-context.md)" "$out"
check "worktree_dir moves the worktree, with {slug} filled in and ../ resolved" \
    "Worktree: $r1/wt out/from-context" "$out"
check_eq "the worktree is there" "from-context" \
    "$(git -C "$r1/wt out/from-context" branch --show-current 2>/dev/null)"
check_eq "a worktree outside the primary writes nothing to info/exclude" "$excluded_before" \
    "$(wc -l < "$primary/.git/info/exclude" | tr -d ' ')"

cat > "$context" <<'CONTEXT'
---
integration_branch:    # Override when auto-detection would get it wrong.
worktree_dir:          # e.g. .claude/worktrees/{slug}
---
CONTEXT
run "$primary" context-unset
check "a field that holds only a comment is unset: the base is detected" \
    "Base:     origin/development at " "$out"
check "and the worktree lands in the default place" \
    "Worktree: $primary/.claude/worktrees/context-unset" "$out"

cat > "$context" <<'CONTEXT'
---
integration_branch: "origin/main"
---
CONTEXT
run "$primary" context-quoted
check "quotes and an origin/ prefix are not part of the branch name" \
    "Base:     origin/main at " "$out"

cat > "$context" <<'CONTEXT'
# Project Context

integration_branch: main
CONTEXT
run "$primary" context-no-frontmatter
check "a line outside the frontmatter is not a field" "Base:     origin/development at " "$out"

cat > "$context" <<'CONTEXT'
---
integration_branch: nope
---
CONTEXT
run "$primary" context-wrong
check "an integration_branch that origin does not have is refused, not replaced by detection" \
    "origin has no branch 'nope'" "$out"
check_nonzero "a wrong integration_branch: exit non-zero" "$rc"
rm -f "$context"

# --- Detection: origin/develop; a worktree root the project already ignores -----------

r2="$tmp/repo-develop"
make_repo "$r2" main develop
printf '.claude/\n' >> "$r2/primary/.gitignore"
run "$r2/primary" detect-develop
check "origin/develop is the base when origin has no development" \
    "Base:     origin/develop at " "$out"
check_eq "a worktree root the project's own .gitignore covers writes no ignore line" \
    "0" "$(exclude_count "$r2/primary")"

# --- Detection: the remote's default branch, with origin/HEAD unset -------------------

r3="$tmp/repo-trunk"
make_repo "$r3" trunk
git -C "$r3/primary" remote set-head origin -d
run "$r3/primary" detect-default
check_zero "neither development nor develop, and origin/HEAD unset: exit 0" "$rc"
check "the remote's default branch is the base" "Base:     origin/trunk at " "$out"

# --- A failed fetch stops the cut -------------------------------------------------------

git -C "$r3/primary" remote set-url origin "$r3/does-not-exist.git"
run "$r3/primary" after-failed-fetch
check "a failed fetch is refused: the base would be stale" "could not fetch origin" "$out"
check_nonzero "a failed fetch: exit non-zero" "$rc"
if git -C "$r3/primary" show-ref --verify --quiet refs/heads/after-failed-fetch; then
    fail "a failed fetch creates no branch"
else
    ok "a failed fetch creates no branch"
fi

# --- Not a repository; no origin ----------------------------------------------------------

mkdir -p "$tmp/plain"
out=$(cd "$tmp/plain" && GIT_CEILING_DIRECTORIES="$tmp" bash "$subject" anything 2>&1); rc=$?
check "outside a git repository it says so" "needs a git repository" "$out"
check_nonzero "outside a git repository: exit non-zero" "$rc"

git -c init.defaultBranch=main init -q "$tmp/lonely"
identify "$tmp/lonely"
git -C "$tmp/lonely" commit -q --allow-empty -m init
run "$tmp/lonely" anything
check "a repository with no origin is refused" "no remote named origin" "$out"
check_nonzero "no origin: exit non-zero" "$rc"

echo
if [ "$failed" -gt 0 ]; then
    echo "FAILED: $failed of $((passed + failed)) assertions"
    exit 1
fi

echo "OK: all $passed assertions passed"
