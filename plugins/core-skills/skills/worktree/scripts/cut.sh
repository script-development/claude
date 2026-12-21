#!/usr/bin/env bash
# Start work on a branch: cut a git worktree for it, or with --here switch the
# current checkout to it. See ../SKILL.md for when to use it and for the trap
# each step guards.
#
# bash 3.2 compatible on purpose (the stock /bin/bash of macOS): no mapfile, no
# associative arrays, and no arrays at all, because "${empty[@]}" is an
# unbound-variable error under `set -u` before bash 4.4. Lists are
# newline-separated strings.

set -u

usage() {
  cat <<'USAGE'
Usage: cut.sh [--here] [--base <branch>] <branch>

  <branch>         The branch to work on. A name that exists neither locally nor
                   on origin is cut new from the integration branch. An existing
                   branch is resumed as it is.
  --here           No worktree: switch the current checkout to the branch.
  --base <branch>  Cut a new branch from origin/<branch> instead of the
                   integration branch.

The integration branch is `integration_branch` in .claude/project-context.md
when set, else origin/development, then origin/develop, then the remote's
default branch.
USAGE
}

die() {
  echo "Error: $*" >&2
  exit 1
}

# A branch name is neither empty nor option-shaped. `--base` as the last
# argument, or `--base --here`, must not fall through to detection: "I named a
# base" and "detect one for me" are two requests.
require_base() { # $1 = value, $2 = the spelling the caller used
  case "$1" in
    "") die "$2 needs a branch name." ;;
    -*) die "$2 got the option '$1', not a branch name." ;;
  esac
}

MODE=worktree
BASE_ARG=""
BRANCH=""

while [ $# -gt 0 ]; do
  case $1 in
    --here) MODE=here ;;
    --base) shift; BASE_ARG=${1-}; require_base "$BASE_ARG" "--base" ;;
    --base=*) BASE_ARG=${1#--base=}; require_base "$BASE_ARG" "--base=" ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Error: unknown option '$1'." >&2; usage >&2; exit 1 ;;
    *)
      if [ -n "$BRANCH" ]; then
        die "one branch per call, got '$BRANCH' and '$1'. A name with a space in it is not a branch name."
      fi
      BRANCH=$1
      ;;
  esac
  shift
done

if [ -z "$BRANCH" ]; then
  echo "Error: no branch named." >&2
  usage >&2
  exit 1
fi

# --- The repository ----------------------------------------------------------

HERE=$(git rev-parse --show-toplevel 2>/dev/null) || die "cut.sh needs a git repository to cut from."

# The primary checkout is the first entry of `git worktree list`. The path is
# everything after "worktree ", not awk's $2: a path with a space would be cut.
PRIMARY=$(git worktree list --porcelain 2>/dev/null | awk '/^worktree / {sub(/^worktree /, ""); print; exit}')
[ -n "$PRIMARY" ] || die "could not locate the primary checkout."

git check-ref-format --branch "$BRANCH" >/dev/null 2>&1 || die "'$BRANCH' is not a valid branch name."

git -C "$PRIMARY" remote get-url origin >/dev/null 2>&1 ||
  die "this repository has no remote named origin, so there is no integration branch to cut from."

# Fetched before anything is read or cut: a new branch cut from a stale
# origin/<base> starts behind, and a branch that exists only on origin would
# read as new and be cut a second time.
git -C "$PRIMARY" fetch --quiet origin ||
  die "could not fetch origin, so the base would be stale. Nothing was changed."

local_has() { git -C "$PRIMARY" show-ref --verify --quiet "refs/heads/$1"; }
remote_has() { git -C "$PRIMARY" show-ref --verify --quiet "refs/remotes/origin/$1"; }

# The worktree that has a branch checked out, or nothing.
checked_out_at() { # $1 = branch
  git -C "$PRIMARY" worktree list --porcelain | awk -v b="branch refs/heads/$1" '
    /^worktree / { sub(/^worktree /, ""); wt = $0 }
    $0 == b { print wt; exit }'
}

# The upstream of a branch as "origin/<name>", or nothing.
upstream_of() { # $1 = branch
  git -C "$PRIMARY" rev-parse --abbrev-ref --symbolic-full-name "$1@{upstream}" 2>/dev/null
}

# --- .claude/project-context.md ------------------------------------------------

# One scalar from the file's YAML frontmatter, or nothing. A field that is
# present but holds only a comment (the state the starter template ships in)
# reads as unset.
context_field() { # $1 = file, $2 = field
  [ -n "$1" ] && [ -f "$1" ] || return 0
  awk -v key="$2" '
    NR == 1 { if ($0 !~ /^---[ \t\r]*$/) exit; next }
    /^---[ \t\r]*$/ { exit }
    index($0, key ":") == 1 { print substr($0, length(key) + 2); exit }
  ' "$1" | sed \
    -e 's/[[:space:]]#.*$//' \
    -e 's/^[[:space:]]*#.*$//' \
    -e 's/^[[:space:]]*//' \
    -e 's/[[:space:]]*$//' \
    -e "s/^[\"']//" \
    -e "s/[\"']\$//"
}

# The current checkout's copy first: it is the one the session reads. The
# primary's copy covers a file that is not tracked.
CONTEXT=""
for candidate in "$HERE/.claude/project-context.md" "$PRIMARY/.claude/project-context.md"; do
  if [ -f "$candidate" ]; then
    CONTEXT=$candidate
    break
  fi
done

# --- The integration branch ----------------------------------------------------

BASE=""
BASE_SOURCE=""
if [ -n "$BASE_ARG" ]; then
  BASE=${BASE_ARG#origin/}
  BASE_SOURCE="--base"
else
  BASE=$(context_field "$CONTEXT" integration_branch)
  BASE=${BASE#origin/}
  if [ -n "$BASE" ]; then
    BASE_SOURCE="integration_branch in .claude/project-context.md"
  else
    for candidate in development develop; do
      if remote_has "$candidate"; then
        BASE=$candidate
        break
      fi
    done
    if [ -z "$BASE" ]; then
      head_ref=$(git -C "$PRIMARY" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
      if [ -z "$head_ref" ]; then
        # origin/HEAD is unset in a repository that was not made by `git clone`.
        git -C "$PRIMARY" remote set-head origin -a >/dev/null 2>&1
        head_ref=$(git -C "$PRIMARY" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
      fi
      BASE=${head_ref#origin/}
    fi
    [ -z "$BASE" ] || BASE_SOURCE="detected"
  fi
fi

# A base somebody named must exist. A detected one always does.
if [ -n "$BASE" ] && ! remote_has "$BASE"; then
  die "origin has no branch '$BASE' ($BASE_SOURCE). Nothing was changed."
fi

# --- New, or resumed -----------------------------------------------------------

if local_has "$BRANCH"; then
  KIND=local
elif remote_has "$BRANCH"; then
  KIND=remote
else
  KIND=new
  [ -n "$BASE" ] ||
    die "could not detect the integration branch. Pass --base <branch>, or set integration_branch in .claude/project-context.md."
fi

NOTES=""
note() { NOTES="$NOTES$1
"; }
FAILED=0

# --- Plain-branch mode: the current checkout, no worktree ----------------------

if [ "$MODE" = here ]; then
  WHERE=$HERE
  current=$(git -C "$HERE" symbolic-ref --quiet --short HEAD 2>/dev/null)
  if [ "$current" = "$BRANCH" ]; then
    STATE="already checked out here"
  else
    at=$(checked_out_at "$BRANCH")
    [ -z "$at" ] ||
      die "'$BRANCH' is checked out at $at. Work there, or switch that checkout to another branch first."
    carried=$(git -C "$HERE" status --porcelain --untracked-files=no 2>/dev/null | head -n 1)
    # `--` after the name: a branch that shares its name with a file is
    # otherwise ambiguous to `git checkout`.
    case $KIND in
      local)  git -C "$HERE" checkout --quiet "$BRANCH" -- ;;
      remote) git -C "$HERE" checkout --quiet --track -b "$BRANCH" "origin/$BRANCH" -- ;;
      new)    git -C "$HERE" checkout --quiet --no-track -b "$BRANCH" "origin/$BASE" -- ;;
    esac || die "git refused to switch to '$BRANCH' (its message is above). Nothing was changed."
    if [ -n "$carried" ]; then
      note "uncommitted changes came along from ${current:-a detached HEAD}. They are now on '$BRANCH'."
    fi
    STATE="resumed"
    [ "$KIND" != new ] || STATE="new"
  fi
fi

# --- Worktree mode ---------------------------------------------------------------

if [ "$MODE" = worktree ]; then
  at=$(checked_out_at "$BRANCH")
  if [ -n "$at" ]; then
    # A branch lives in one worktree at a time, and it is never forced out.
    [ "$at" != "$PRIMARY" ] ||
      die "'$BRANCH' is checked out in the primary checkout at $PRIMARY. Work there, or switch it to another branch first."
    [ -d "$at" ] ||
      die "'$BRANCH' belongs to a worktree at $at that is gone from disk. Run \`git worktree prune\`, then cut again."
    WHERE=$at
    STATE="already cut, reused"
  else
    # Where it lands: worktree_dir with {slug} filled in, else .claude/worktrees/.
    # The slug is the branch name with "/" as "-". Prefix and suffix are joined
    # by hand: a ${var//pattern/name} would read a "&" in the name as the match
    # on bash 5.2.
    slug=$(printf '%s' "$BRANCH" | tr '/' '-')
    template=$(context_field "$CONTEXT" worktree_dir)
    [ -n "$template" ] || template='.claude/worktrees/{slug}'
    case "$template" in
      *'{slug}'*) target="${template%%\{slug\}*}$slug${template#*\{slug\}}" ;;
      *)          target="${template%/}/$slug" ;;
    esac
    case "$target" in
      /*) ;;
      *)  target="$PRIMARY/$target" ;;
    esac

    # Resolve the parent, so a "../" in worktree_dir is not mistaken for a path
    # inside the primary checkout below.
    parent=$(dirname "$target")
    mkdir -p "$parent" || die "could not create $parent."
    parent=$(cd "$parent" && pwd -P) || die "could not resolve $parent."
    target="$parent/$(basename "$target")"

    # A path that exists is never reused: it is somebody's files.
    candidate=$target
    n=2
    while [ -e "$candidate" ] || [ -L "$candidate" ]; do
      candidate="$target-$n"
      n=$((n + 1))
    done
    target=$candidate

    # A worktree inside the primary checkout must be ignored there, or
    # `git status` and `git add -A` in the primary see a whole second checkout.
    # info/exclude is the ignore list that is never committed, so no tracked
    # file changes.
    case "$target" in
      "$PRIMARY"/*)
        rel=${target#"$PRIMARY"/}
        if ! git -C "$PRIMARY" check-ignore -q -- "$rel"; then
          common=$(git -C "$PRIMARY" rev-parse --git-common-dir)
          case "$common" in
            /*) ;;
            *)  common="$PRIMARY/$common" ;;
          esac
          rel_parent=$(dirname "$rel")
          if [ "$rel_parent" = "." ]; then
            pattern="/$rel/"
          else
            pattern="/$rel_parent/"
          fi
          mkdir -p "$common/info" || die "could not create $common/info."
          printf '%s\n' "$pattern" >> "$common/info/exclude" || die "could not write $common/info/exclude."
        fi
        ;;
    esac

    # --no-track is the guard against the upstream trap. A branch cut from
    # origin/<base> tracks origin/<base> by default. Measured on git 2.53: a
    # plain `git push` then lands on <base> with push.default=upstream, and with
    # git's default it refuses and prints `git push origin HEAD:<base>` as its
    # first suggestion.
    case $KIND in
      new)    add_out=$(git -C "$PRIMARY" worktree add --no-track -b "$BRANCH" "$target" "origin/$BASE" 2>&1) ;;
      local)  add_out=$(git -C "$PRIMARY" worktree add "$target" "$BRANCH" 2>&1) ;;
      remote) add_out=$(git -C "$PRIMARY" worktree add --track -b "$BRANCH" "$target" "origin/$BRANCH" 2>&1) ;;
    esac || {
      printf '%s\n' "$add_out" >&2
      die "git could not add the worktree at $target."
    }
    WHERE=$target
    STATE="resumed"
    [ "$KIND" != new ] || STATE="new"
  fi
fi

# --- Env files: the primary checkout's gitignored .env* files --------------------
# Worktree mode only. --directory collapses a wholly ignored directory into one
# entry, which keeps out node_modules/ and vendor/. A file that already exists
# in the worktree is kept: one that differs is more often a deliberate override
# than drift.

COPIED=""
KEPT=""
if [ "$MODE" = worktree ]; then
  where_real=$(cd "$WHERE" && pwd -P)
  while IFS= read -r -d '' f; do
    case "$f" in
      */) continue ;;
    esac
    name=${f##*/}
    case "$name" in
      .env*) ;;
      *) continue ;;
    esac
    src="$PRIMARY/$f"
    dst="$WHERE/$f"
    [ -f "$src" ] || continue
    if [ -e "$dst" ] || [ -L "$dst" ]; then
      KEPT="$KEPT$f
"
      continue
    fi
    # The resolved parent must sit inside the worktree. A directory that was
    # replaced by a symlink would otherwise carry the secret out of it.
    dst_dir=""
    if mkdir -p "$(dirname "$dst")" 2>/dev/null; then
      dst_dir=$(cd "$(dirname "$dst")" && pwd -P)
    fi
    case "${dst_dir:-}/" in
      "$where_real"/*) ;;
      *)
        echo "Error: $f would land in ${dst_dir:-an unreadable path}, outside $WHERE. Not copied." >&2
        FAILED=1
        continue
        ;;
    esac
    if cp "$src" "$dst"; then
      COPIED="$COPIED$f
"
    else
      echo "Error: could not copy $f into $WHERE." >&2
      FAILED=1
    fi
  done < <(git -C "$PRIMARY" ls-files -z --others --ignored --exclude-standard --directory)
fi

# --- The hand-back -----------------------------------------------------------------

join_lines() { # newline-separated stdin -> "a, b, c"
  awk 'NF { printf "%s%s", (n++ ? ", " : ""), $0 } END { if (n) print "" }'
}

upstream=$(upstream_of "$BRANCH")
if [ -n "$upstream" ]; then
  tracking="tracks $upstream"
else
  tracking="no upstream"
fi

if [ "$MODE" = here ]; then
  echo "Checkout: $WHERE"
else
  echo "Worktree: $WHERE"
fi
echo "Branch:   $BRANCH ($STATE, $tracking)"

if [ "$KIND" = new ]; then
  echo "Base:     origin/$BASE at $(git -C "$PRIMARY" rev-parse --short "origin/$BASE") ($BASE_SOURCE)"
elif [ -n "$BASE" ]; then
  echo "Base:     not applied, the branch already exists. The integration branch is origin/$BASE ($BASE_SOURCE)."
else
  echo "Base:     not applied, the branch already exists."
fi

if [ "$MODE" = worktree ]; then
  if [ -n "$COPIED" ]; then
    echo "Env:      copied $(printf '%s' "$COPIED" | join_lines)"
  else
    echo "Env:      nothing copied"
  fi
  if [ -n "$KEPT" ]; then
    echo "          kept as they were: $(printf '%s' "$KEPT" | join_lines)"
  fi

  # Dependencies are reported, not installed: whether to install, and with which
  # command, is the project's call (.claude/project-context.md, Worktrees > Setup).
  installs=""
  for pair in \
    "composer.lock=composer install" \
    "package-lock.json=npm install" \
    "pnpm-lock.yaml=pnpm install" \
    "yarn.lock=yarn install" \
    "uv.lock=uv sync" \
    "poetry.lock=poetry install"; do
    lock=${pair%%=*}
    cmd=${pair#*=}
    while IFS= read -r found; do
      [ -n "$found" ] || continue
      dir=$(dirname "$found")
      if [ "$dir" = "." ]; then
        installs="$installs            $cmd
"
      else
        installs="$installs            (cd $dir && $cmd)
"
      fi
    done < <(git -C "$WHERE" ls-files -- ":(glob)$lock" ":(glob)*/$lock")
  done
  if [ -n "$installs" ]; then
    echo "Deps:     not installed. The lockfiles ask for, from the worktree root:"
    printf '%s' "$installs"
  else
    echo "Deps:     no lockfile at the root or one level down"
  fi
fi

# A resumed branch that tracks the integration branch is the upstream trap, made
# by hand before this script ran. Reported, not repaired: the branch is not new.
if [ "$KIND" != new ] && [ -n "$BASE" ] && [ "$BRANCH" != "$BASE" ] && [ "$upstream" = "origin/$BASE" ]; then
  echo "Warning:  $BRANCH tracks origin/$BASE, so a plain \`git push\` from it can land on $BASE."
  echo "          Drop it with: git -C '$WHERE' branch --unset-upstream"
fi

# Shared state. The copied env files are the primary's, so both checkouts point
# at whatever those files name. Key names only: a value may be a secret.
if [ -n "$COPIED" ]; then
  shared=""
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    keys=$(awk '
      /^[ \t]*(export[ \t]+)?[A-Za-z_][A-Za-z0-9_]*[ \t]*=/ {
        k = $0
        sub(/=.*$/, "", k); sub(/^[ \t]*(export[ \t]+)?/, "", k); sub(/[ \t]+$/, "", k)
        if (toupper(k) ~ /PORT|DATABASE|DB_NAME|REDIS|CACHE|QUEUE|BUCKET/) print k
      }' "$WHERE/$f" | sort -u | tr '\n' ' ')
    if [ -n "$keys" ]; then
      shared="$shared            $f: ${keys% }
"
    fi
  done <<EOF
$COPIED
EOF
  if [ -n "$shared" ]; then
    echo "Warning:  the copied env files are the primary checkout's, so both checkouts use the"
    echo "          same database, ports, cache, queue or bucket wherever these keys name one:"
    printf '%s' "$shared"
    echo "          Two checkouts that run at once then share that state. Nothing was changed for it."
  fi
fi

if [ -n "$NOTES" ]; then
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    echo "Note:     $line"
  done <<EOF
$NOTES
EOF
fi

if [ "$FAILED" -eq 1 ]; then
  echo "Error: the cut is done, but an env file above was not copied." >&2
  exit 1
fi
