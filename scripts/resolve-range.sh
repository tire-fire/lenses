#!/usr/bin/env bash
set -euo pipefail

PREVIOUS=""
if [[ "${1:-}" == "--followup" ]]; then
  if [[ $# -lt 2 || $# -gt 3 || -z "$2" || ( $# == 3 && -z "$3" ) ]]; then
    echo "Usage: resolve-range.sh --followup <previous-head> [base-ref|base..target]" >&2
    exit 1
  fi
  PREVIOUS="$2"
  shift 2
fi
ARG="${1:-}"
if [[ $# -gt 1 || "$ARG" == -* || "$ARG" == *...* ]]; then
  echo "Usage: resolve-range.sh [base-ref|base..target]" >&2
  exit 1
fi

commit_id() {
  git rev-parse --verify --end-of-options "${1}^{commit}"
}

if [[ "$ARG" == *".."* ]]; then
  BASE_REF="${ARG%%..*}"
  BASE="$(commit_id "$BASE_REF")"
  BASE_TIP="$BASE"
  HEAD_REF="$(commit_id "${ARG#*..}")"
else
  HEAD_REF="$(commit_id HEAD)"
  if [[ -n "$ARG" ]]; then
    BASE_REF="$ARG"
  else
    REMOTE="origin"
    if git remote | grep -qx "upstream"; then
      REMOTE="upstream"
    fi
    PR_BASE="$(gh pr view --json baseRefName -q .baseRefName 2>/dev/null || true)"
    if [[ -n "$PR_BASE" ]]; then
      BASE_REF="$REMOTE/$PR_BASE"
    else
      DEF_BRANCH="$(git remote show "$REMOTE" 2>/dev/null | sed -n 's/.*HEAD branch: //p' | head -n1)"
      BASE_REF="$REMOTE/${DEF_BRANCH:-main}"
    fi
  fi
  BASE_TIP="$(commit_id "$BASE_REF")"
  BASE="$(git merge-base "$BASE_TIP" "$HEAD_REF")"
fi

CONTEXT_RANGE="${BASE}..${HEAD_REF}"
AHEAD_ON_BASE="$(git rev-list --count "${BASE}..${BASE_TIP}")"
if [[ -n "$PREVIOUS" ]]; then
  BASE="$(commit_id "$PREVIOUS")"
  if ! git merge-base --is-ancestor "$BASE" "$HEAD_REF"; then
    echo "Previous reviewed head is not an ancestor of the target; start a full review." >&2
    exit 1
  fi
fi
RANGE="${BASE}..${HEAD_REF}"
COMMIT_COUNT="$(git rev-list --count "$RANGE")"

DIFF_FILES="$(git diff --name-only "$RANGE" | sort -u)"
LOG_FILES="$(git log --format= --name-only "$RANGE" | sed '/^$/d' | sort -u)"
EXTRA_IN_LOG="$(comm -13 <(printf '%s\n' "$DIFF_FILES") <(printf '%s\n' "$LOG_FILES") || true)"

echo "BASE_REF=$BASE_REF"
echo "BASE=$BASE"
echo "CONTEXT_RANGE=$CONTEXT_RANGE"
echo "RANGE=$RANGE"
echo "COMMITS_IN_RANGE=$COMMIT_COUNT"
echo "BASE_COMMITS_AHEAD_OF_MERGE_BASE=$AHEAD_ON_BASE"

while IFS= read -r sha; do
  [[ -z "$sha" ]] && continue
  cfiles="$(git diff --name-only "${sha}^" "$sha" | tr '\n' ' ')"
  echo "COMMIT $(git log -1 --format='%h %s' "$sha") | files: $cfiles"
done < <(git rev-list --reverse "$RANGE")

if [[ -n "$EXTRA_IN_LOG" ]]; then
  echo "WARN_TOUCHED_THEN_REVERTED_FILES:"
  printf '%s\n' "$EXTRA_IN_LOG"
fi
