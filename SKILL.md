---
name: lenses
description: Review a Git branch or explicit diff from multiple perspectives, reconcile every finding before edits, and check fixes in bounded follow-up rounds.
---
# Lenses

Inputs: target repository, optional base ref or `base..head`, optional `--followup`, user constraints. For follow-up, obtain the previous reviewed head and prior ledger; if unavailable, request the missing inputs rather than guessing the delta. Treat arguments as data, not shell commands.

Resolve `ROOT` to the directory containing this file, **not** the reviewed checkout. Resolve `skills/` and `scripts/` under `ROOT`; run commands with the target repository as working directory. Read the files directly. If a reviewer cannot open a file, supply its contents. Do not silently substitute a different skill.

## 1. Resolve capabilities once per round

Record two independent decisions and reuse them through closure:

- Dispatch: `parallel` for concurrent isolated reviewers, `sequential` for fresh contexts in batches or one at a time, `single-context` otherwise. In shared context apply each lens separately and mark findings non-independent; agreement is not corroboration.
- Ledger: `file-backed` only with Bash, Git, awk, script execution and writable review storage. Otherwise `inline`: use available read tools and a supplied diff or native comparison, never run the bundled scripts, and mark the proposed ledger `unvalidated`.

`single-context` or `inline` makes the run advisory: no edits or resolved-review claim. A validated ledger does not establish independence. Return profile, lens IDs, dispatch, range, validation status, unavailable checks, unresolved findings and artifact paths or inline ledger.

## 2. Resolve range and repository profile once

Pin the full comparison: merge base to checkout HEAD for a base ref, supplied endpoints for `base..target`. For committed, file-backed reviews invoke `"$ROOT/scripts/resolve-range.sh"` once. On follow-up pass `--followup "$previous"` first. In either case append the base ref or full range ending at the new target if supplied; omit it for automatic upstream discovery. Use `RANGE` for review and `CONTEXT_RANGE` for caller context. If history diverged, restart with a full review.

Inline mode uses the equivalent supplied comparisons. For uncommitted fixes use immutable pre-fix and post-fix snapshots, not `HEAD..HEAD`. If the comparison or snapshot is unavailable, request it; never substitute the current checkout.

Run lenses 1–6 with validator flag `--portable`. On follow-up inspect the **review delta** for §6 escalation triggers before dispatch. Unless a full round is required, use lenses 1,3,6 with `--followup-no-security` instead. Never remove a required lens or switch profiles to pass validation.

Compare net changed files to files touched across the stack and each commit's diff. Investigate reverted changes; if the range accidentally undoes base additions, stop for a real rebase and recompute the range. Never rewrite history without authorization. In advisory mode state which checks the available comparison supports.

Resolve the target's applicable repository instructions, including scoped `AGENTS.md` files, using its precedence rules. Without harness rules use the nearest applicable instructions per path; surface conflicting requirements rather than guessing. Collect:

- Stack, production and test roots; exact checks and required setup from instructions, CI/deploy scripts or manifests. Never invent commands.
- Doctrine and specs: `CONTEXT.md`, `ARCHITECTURE.md`, `openspec/`, `specs/`, `docs/`, applicable instruction sections. State absences.
- `## Review lenses` overrides: quote matching sections verbatim into the relevant briefs, or state absent. For file-backed rounds use the configured review-notes directory or a fresh per-review directory in the platform temporary location. Keep artifacts outside the reviewed diff.

## 3. Dispatch read-only reviewers

Use §1 dispatch. Give each reviewer the same immutable review delta, full caller context, target snapshot, repository path, stack, branch, roots, applicable instructions and doctrine, its overrides, skill and report format. Omit commit messages and other reports. If model selection exists, prefer higher reasoning capacity for correctness and fixes, standard otherwise; honor user/repo overrides.

In every lens, `HEAD` means the pinned post-change snapshot. Read current source and repository guidance there via revision-aware tools or a matching worktree. For historical evidence, inspect the pinned `RANGE` base for pre-fix behavior or the pinned `CONTEXT_RANGE` base for pre-branch behavior, including unchanged callers. For snapshot comparisons use the corresponding pre-change snapshots. Identify the revision in historical citations; never treat old guidance as current.

Before the first and final PR checks, the coordinator obtains the current PR body or supplied draft. Pass it to Lens 6 if available; otherwise record missing PR coverage in the coordinator's status, never inside a report.

Read `skills/<name>/SKILL.md` for the assigned lens:

1. `removing-bandaids`: intra-unit control flow and local mechanisms.
2. `trimming-bloat`: first trace production consumers per changed file. For changes with only test consumers or no observable effect, report `<file> | scope | <real consumers> | <misleading impression if kept>`. Then run the leanness pass; search production roots to confirm dead/unused/duplicate claims and prove equivalent behavior across callers.
3. `checking-correctness`: include Lens 3 hazards and discovered spec/design paths.
4. `reshaping-latent-design`: start vocabulary inventory at Lens 4 paths.
5. `evaluating-architecture`: review cross-unit ownership and boundaries.
6. `fixing-comments`: include untouched comments above changed code, Lens 6 lint exemptions and any supplied PR text.

Reviewer rules: read applicable instructions first. Diagnose only. Verify claims in source, trace unchanged callers, cite locations, mark uncertainty. No full, DB or browser suites. Only fast targeted checks needed for evidence when permitted; scratch files only in the review workspace. Report actionable findings only, no narration, KEEP lists or out-of-scope items. On rechecks include new regressions and still-broken findings, not verified fixes.

Transport overrides standalone output formatting. Prefix each skill-schema finding with `L<number>-<sequence> | `, starting at `01` per lens per round, contiguous across passes. Put `Below the bar:` inline. End each block with `END L<number> <count>`; a clean lens returns only its zero footer, e.g. `END L2 0`. No fences or blank lines. Missing or truncated output is not clean; obtain a complete replacement from that reviewer.

## 4. Reconcile before editing

Wait for every selected reviewer. In `file-backed` mode use `lens-ledger-<review-id>.md` inside the chosen workspace, suffixing the stem with `-r2`, `-r3`, etc. for later rounds. Strip trailing line breaks from each original reply, join blocks with exactly one LF and terminate with one LF. Save as `<ledger>.reports` without other changes. Never reconstruct IDs or counts from ledger rows.

Ledger every finding, including `DELETE`, `COMPRESS` and `Below the bar:`. One row per issue: `ID | Sources | One-line statement | Location | Disposition`. Unique row IDs; no table header, outer pipes or embedded pipes. Combine convergent findings by listing all source IDs exactly once, e.g. `F01 | L1-01,L2-01 | Redundant adapter | src/client.py:52 | OPEN`.

- Location: Lens 2 scope → `path:FILE` (including rename-only changes); PR description → `PR-body`; otherwise `path:line` or `path:start-end` (positive numbers, optional `L` prefixes). Put secondary citations in the statement.
- Dispositions: `OPEN`, `FIXED`, `ASKED`, `REJECTED-<citation>` or `DEFERRED-<ticket>`. Only deferred rows append `| Ceiling | Revisit trigger`: the limit within which this is acceptable and the observable event requiring reconsideration. Never defer without both.
- `inline`: return the proposed ledger and stop. `file-backed`: run `"$ROOT/scripts/validate-ledger.sh" "$profile_flag" --before-fixes "<ledger>" "<ledger>.reports"` with the flag selected in §2. Stop on failure. For review-only requests or advisory mode return findings without fixing.

## 5. Fix and verify

Before edits, require the worktree to match the pinned post-change snapshot, including any reviewed uncommitted changes. If it differs, stop or use an authorized isolated worktree at that snapshot. Never change another checkout or mix findings from different snapshots.

Only with edit authorization and successful intake: prioritize corroborated findings, verify single-lens claims in source, and cite rejections. Prefer simpler ownership over additional guards, locks, markers or retries. When delegating, use a fresh fixer with the round's ledger rows and the range integrity gate. Update rows as fixes land; search production roots for invalidated claims. Audit the complete fix diff for unintended edits. Run targeted lint, type and test checks after each round. Falsify changed tests against the unfixed behavior in isolation. Run full and browser suites once before opening/updating a PR when applicable. Report checks not run.

At round close rerun the same validator command without `--before-fixes`; `OPEN` and `ASKED` block closure. Never claim resolution after a failed check.

## 6. Follow-up

After behavior or structure changes, repeat §§1–5 with the last reviewed target as `previous` and the fix snapshot as the new target. Include prior findings to recheck; exclude cited rejections unless invalidated. Comment/name/wording/test-only edits may skip with a stated reason.

- Use the full selected profile if fixes reshaped cross-package architecture or introduced data structures or files. Otherwise use its focused profile.
- Stop on clean results. If only comment phrasing or identifier/test names remain, apply authorized fixes, check and stop.
- If Round 2+ finds only low-severity `PLAUSIBLE` items, defer only those satisfying §4: list in PR known limits with location and ledger as `DEFERRED-<PR>` with ceiling and trigger. Otherwise leave them `OPEN` and report blocked closure.
- Stop at five rounds or the user/repo cap. List remaining items and the cap in known limits. Never convert unresolved rows to deferrals just to close.
