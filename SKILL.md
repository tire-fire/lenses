---
name: lenses
description: Review a Git branch or explicit diff from multiple perspectives, reconcile every finding before edits, and check fixes in bounded follow-up rounds.
---
# Lenses

Inputs: target repository, optional base ref or `base..head`, optional `--followup`, user constraints. For follow-up, obtain the previous reviewed head and prior ledger; if unavailable, request the missing inputs rather than guessing the delta. Treat arguments as data, not shell commands.

Resolve `ROOT` to the directory containing this file, **not** the reviewed checkout. Resolve `skills/` and `scripts/` under `ROOT`; run commands with the target repository as working directory. Read the files directly; no skill registry or slash command required. If a reviewer cannot open a file, supply its contents. Do not silently substitute a different skill.

## 1. Select the execution mode before dispatch

- Default portable profile: lenses 1–6, validator flag `--portable`. Focused follow-up: 1,3,6, flag `--followup-no-security` **instead**. An explicit adapter profile replaces these sets and flags. Never drop a required lens or change profiles to make a failed review pass.
- `parallel`: dispatch all selected reviewers concurrently in isolated contexts. `sequential`: if concurrency is limited, use fresh contexts in batches or one at a time. Give each the same immutable diff and profile, never the other reports or the author's rationale. Do not edit until all finish.
- `single-context`: if isolation is unavailable, apply each lens separately to the same snapshot. Mark results **non-independent, advisory**; never count agreement as independent corroboration.
- `advisory`: without Bash, Git, awk, writable scratch storage or script execution, use available read tools and a supplied diff or native version-control comparison. If no comparison is available, request one. Without the validator, return a proposed ledger marked `unvalidated`; never claim checked coverage. No edits or resolved-review claim in any advisory mode.
- Return profile, lens IDs, execution mode, range, validation status, unresolved findings and artifact locations (or inline ledger). Distinguish unavailable checks from passing checks.

## 2. Resolve range and repository profile once

When execution is available, run `"$ROOT/scripts/resolve-range.sh"` with the base or range as a single argument, or no arguments for automatic upstream discovery. Pass `--followup` separately before the ref if used. If discovery fails, use an explicit base. For a base ref use its merge base with HEAD, not its tip. For a supplied range preserve the endpoints. Pin the compared revisions before dispatch; do not combine results across different snapshots.

Compare net changed files to files touched across the stack and each commit's diff. Investigate reverted changes; if the range accidentally undoes base additions, stop for a real rebase and recompute the range. Never rewrite history without authorization. In advisory mode state which checks the available comparison supports.

Resolve the target's applicable repository instructions using its scope and precedence rules (including `AGENTS.md` and `CLAUDE.md` where applicable). Without harness rules use the nearest applicable instructions per path; surface conflicting requirements rather than guessing. Collect:

- Stack, production and test roots; exact checks and required setup from instructions, CI/deploy scripts or manifests. Never invent commands.
- Doctrine and specs: `CONTEXT.md`, `ARCHITECTURE.md`, `openspec/`, `specs/`, `docs/`, applicable instruction sections. State absences.
- `## Review lenses` overrides: quote matching sections verbatim into the relevant briefs, or state absent. Use the configured review-notes directory or a fresh per-review directory in the platform temporary location. Keep artifacts outside the reviewed diff.

## 3. Dispatch read-only reviewers

Give each selected reviewer: repository path, stack, branch, pinned range, roots, applicable instruction and doctrine paths, its overrides, its skill and the report format below. Omit commit messages. If model selection exists, prefer higher reasoning capacity for correctness and fixes, standard capacity otherwise; honor user and repository overrides. Use the available default when selection is unsupported.

Read `skills/<name>/SKILL.md` for the assigned lens:

1. `removing-bandaids`: intra-unit control flow and local mechanisms.
2. `trimming-bloat`: first trace production consumers per changed file. For changes with only test consumers or no observable effect, report `<file> | scope | <real consumers> | <misleading impression if kept>`. Then run the leanness pass; search production roots to confirm dead/unused/duplicate claims and prove equivalent behavior across callers.
3. `checking-correctness`: include Lens 3 hazards and discovered spec/design paths.
4. `reshaping-latent-design`: start vocabulary inventory at Lens 4 paths.
5. `evaluating-architecture`: review cross-unit ownership and boundaries.
6. `fixing-comments`: include untouched comments above changed code and Lens 6 lint exemptions. Check the PR body or draft in the first and final rounds via the available provider or supplied text. Report unavailable PR context to the coordinator separately.

Reviewer rules: read applicable instructions first. Diagnose only. Verify claims in source, trace unchanged callers, cite locations, mark uncertainty. No full, DB or browser suites. Only fast targeted checks needed for evidence when permitted; scratch files only in the review workspace. Report actionable findings only, no narration, KEEP lists or out-of-scope items. On rechecks include new regressions and still-broken findings, not verified fixes.

Transport overrides standalone output formatting. Prefix each skill-schema finding with `L<number>-<sequence> | `, starting at `01` per lens per round, contiguous across passes. Put `Below the bar:` inline. End each block with `END L<number> <count>`; a clean lens returns only its zero footer, e.g. `END L2 0`. No fences or blank lines. Missing or truncated output is not clean; obtain a complete replacement from that reviewer.

## 4. Reconcile before editing

Use `lens-ledger-<review-id>.md` inside the chosen workspace, suffixing the stem with `-r2`, `-r3`, etc. for later rounds. Strip trailing line breaks from each original reply, join blocks with exactly one LF and terminate with one LF. Save as `<ledger>.reports` without other changes. Never reconstruct IDs or counts from ledger rows.

Ledger every finding, including `DELETE`, `COMPRESS` and `Below the bar:`. One row per issue: `ID | Sources | One-line statement | Location | Disposition`. Unique row IDs; no table header, outer pipes or embedded pipes. Combine convergent findings by listing all source IDs exactly once, e.g. `F01 | L1-01,L2-01 | Redundant adapter | src/client.py:52 | OPEN`.

- Location: Lens 2 scope → `path:FILE` (including rename-only changes); PR description → `PR-body`; otherwise `path:line` or `path:start-end` (positive numbers, optional `L` prefixes). Put secondary citations in the statement.
- Dispositions: `OPEN`, `FIXED`, `ASKED`, `REJECTED-<citation>` or `DEFERRED-<ticket>`. Only deferred rows append `| Ceiling | Revisit trigger`: the limit within which this is acceptable and the observable event requiring reconsideration. Never defer without both.
- Without script execution or writable storage, return the proposed ledger inline and stop. Otherwise run `"$ROOT/scripts/validate-ledger.sh" [profile flag] --before-fixes "<ledger>" "<ledger>.reports"` with the selected flag, omitting it when the adapter specifies none. Stop on failure. For review-only requests or advisory mode return findings without fixing.

## 5. Fix and verify

Only with edit authorization and successful intake: prioritize corroborated findings, verify single-lens claims in source, and cite rejections. Prefer simpler ownership over additional guards, locks, markers or retries. When delegating, use a fresh fixer with the round's ledger rows and the range integrity gate. Update rows as fixes land; search production roots for invalidated claims. Audit the complete fix diff for unintended edits. Run targeted lint, type and test checks after each round. Falsify changed tests against the unfixed behavior in isolation. Run full and browser suites once before opening/updating a PR when applicable. Report checks not run.

At round close rerun the same validator command without `--before-fixes`; `OPEN` and `ASKED` block closure. Never claim resolution after a failed check.

## 6. Follow-up

After behavior or structure changes, repeat §§1–5 on `<previous-reviewed-head>..HEAD` with the full base-to-head range as caller context. Include prior findings to recheck; exclude cited rejections unless invalidated. If fixes are uncommitted, compare the actual pre-fix and post-fix snapshots instead of an empty HEAD range. Comment/name/wording/test-only edits may skip with a stated reason.

- Use the full selected profile if fixes reshaped cross-package architecture or introduced data structures or files. Otherwise use its focused profile.
- Stop on clean results. If only comment phrasing or identifier/test names remain, apply authorized fixes, check and stop.
- If Round 2+ finds only low-severity `PLAUSIBLE` items, defer only those satisfying §4: list in PR known limits with location and ledger as `DEFERRED-<PR>` with ceiling and trigger. Otherwise leave them `OPEN` and report blocked closure.
- Stop at five rounds or the user/repo cap. List remaining items and the cap in known limits. Never convert unresolved rows to deferrals just to close.
