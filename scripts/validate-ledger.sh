#!/usr/bin/env bash
set -euo pipefail

expected="1234567"
before=0
while [[ "${1:-}" == --* ]]; do
  case "$1" in
    --before-fixes) before=1 ;;
    --portable|--followup|--followup-no-security)
      if [[ "$expected" != 1234567 ]]; then
        echo "Specify only one review profile" >&2
        exit 1
      fi
      case "$1" in
        --portable) expected=123456 ;;
        --followup) expected=1367 ;;
        --followup-no-security) expected=136 ;;
      esac
      ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done
if [[ $# != 2 || ! -f "$1" || ! -f "$2" ]]; then
  echo "Usage: validate-ledger.sh [--before-fixes] [--portable|--followup|--followup-no-security] <ledger-file> <reports-file>" >&2
  exit 1
fi

awk -F '|' -v expected="$expected" -v before="$before" '
function error(message) {
  print FILENAME ":" FNR ": " message > "/dev/stderr"
  invalid = 1
}
function trim(s) {
  sub(/^[[:space:]]+/, "", s)
  sub(/[[:space:]]+$/, "", s)
  return s
}
function location(s, lines) {
  if (s == "PR-body" || s ~ /^.+:FILE$/) return 1
  if (s !~ /^.+:L?[1-9][0-9]*(-L?[1-9][0-9]*)?$/) return 0
  sub(/^.*:/, "", s)
  gsub(/L/, "", s)
  return split(s, lines, "-") == 1 || lines[1] + 0 <= lines[2] + 0
}
FILENAME == ARGV[1] {
  if ($0 ~ /^END L[1-7] (0|[1-9][0-9]*)$/) {
    lens = substr($0, 5, 2)
    if (!index(expected, substr(lens, 2)) || ended[lens]++)
      error("unexpected or duplicate footer: " lens)
    if ((active && active != lens) || substr($0, 8) != count + 0)
      error("wrong lens or count: " $0)
    active = ""
    count = 0
    next
  }
  if (!active) active = substr($0, 1, 2)
  id = sprintf("%s-%02d", active, ++count)
  if (active !~ /^L[1-7]$/ || trim($1) != id || trim($2) == "")
    error("expected " id " | finding")
  pending[id] = 1
  next
}
# Ledger: ID | Sources | Statement | Location | Disposition [| Ceiling | Revisit trigger]
/^(#|[[:space:]]*$)/ { next }
{
  for (i = 1; i <= NF; i++) $i = trim($i)
  if ($1 !~ /^[A-Za-z0-9_-]+$/ || rows[$1]++ || !$3)
    error("invalid or duplicate ledger row: " $1)
  if (!location($4)) error("invalid location: " $4)
  n = split($2, ids, ",")
  if (!n) error("missing source IDs")
  for (i = 1; i <= n; i++) {
    id = trim(ids[i])
    if (!(id in pending)) error("unknown or repeated source: " id)
    delete pending[id]
  }
  if ($5 ~ /^DEFERRED-[^[:space:]]+$/) {
    if (NF != 7 || !$6 || !$7) error("deferral requires ceiling and revisit trigger")
  } else if (NF != 5 || $5 !~ /^(OPEN|ASKED|FIXED|REJECTED-[^[:space:]]+)$/) {
    error("invalid disposition or field count")
  } else if (!before && ($5 == "OPEN" || $5 == "ASKED")) {
    print "Unresolved: " $1 > "/dev/stderr"
    unresolved = 1
  }
}
END {
  if (active) error("unterminated report: " active)
  for (i = 1; i <= length(expected); i++) {
    lens = "L" substr(expected, i, 1)
    if (!ended[lens]) error("missing report: " lens)
  }
  for (id in pending) error("missing from ledger: " id)
  if (invalid) exit 1
  if (unresolved) exit 2
  print before ? "OK: All findings accounted for." : "OK: All findings accounted for and resolved."
}
' "$2" "$1"
