# lenses

A branch review protocol for coding agents. Each lens investigates a different
question. The coordinator reconciles every reported finding against a ledger
before making fixes.

## Use from any harness

Point the agent at a checkout of this repository. Keep `SKILL.md`, `skills/`
and `scripts/` together. The agent can read the files directly.

```text
Read /path/to/lenses/SKILL.md and review the current repository against main.
Report findings only.
```

The root `SKILL.md` runs lenses 1–6. Lens 7 is a separate skill, not part of
the orchestrated review. Specify a base ref or `base..head` to avoid relying
on remote discovery.

For `--followup`, supply the previous reviewed head and ledger. For committed,
file-backed follow-ups, the coordinator runs
`scripts/resolve-range.sh --followup <previous-head> [base-ref|base..target]`
once. Omit the comparison for automatic upstream discovery. `RANGE` is the fix
delta; `CONTEXT_RANGE` is the full branch comparison.

Inline reviews use supplied or native comparisons without running scripts.
For uncommitted fixes, compare immutable pre-fix and post-fix snapshots.
An explicit target need not be checked out for review; edits require a matching
worktree.

| Available capabilities | Result |
|---|---|
| Concurrent isolated agents | Parallel independent reviews |
| One isolated agent at a time | Sequential independent reviews |
| Only one shared context | Non-independent, advisory findings |
| No script execution or writable scratch space | Advisory ledger only; supply a diff if the agent cannot compare revisions |

Validated reviews require Git, Bash, awk, writable temporary storage and access
to the target and Lenses files. GitHub CLI is optional. Advisory runs never edit.

## The seven lenses

| # | Lens | Question it asks | Skill |
|---|------|------------------|-------|
| 1 | removing-bandaids | What intra-unit accidental complexity (timing loops, dead transitions, local band-aid guards, shallow wrappers) can be removed so the code does its job directly? | bundled |
| 2 | trimming-bloat | What breaks if this change disappears? Does another module already provide the behavior, or could an existing owner provide it without coupling layers? Can a library, platform feature or simpler implementation preserve failure behavior too? | bundled (MIT, derived from ponytail by Dietrich Gebert) |
| 3 | checking-correctness | Where does functional or concurrency logic break, does each new guard cover every reader of what it guards, is every claim the repo's specs and design docs make about the changed code true, and can each new code path actually fire in the shipping build? | bundled |
| 4 | reshaping-latent-design | What data representation or canonical/internal repo abstraction is this code secretly trying to be, and what structure disappears if it becomes that? | bundled |
| 5 | evaluating-architecture | Across units and layers, is each fact stored where its decision is made, and what single change would force both sides of a boundary to move? | bundled |
| 6 | fixing-comments | Is every comment (including untouched docstrings above modified code) that asserts a mechanism true? Then delete, compress or keep (ignoring formatter-only alignment hunks). | bundled |
| 7 | auditing-security | Did the diff remove a security guard, violate a trust boundary or threat-model invariant (IDOR, confused deputy, injection, secret leak, fail-open API, asymmetric DoS), or drift from the repo's threat model? | bundled |

Lenses 1, 4, and 5 have explicit non-overlapping structural boundaries, and Lenses 3
and 7 split functional/concurrency correctness from adversarial security, so findings
are owned by one lens rather than reported multiple times in different vocabulary:
Lens 1 owns intra-unit control flow and local mechanisms, Lens 3 owns functional and
concurrency correctness, Lens 4 owns data representation and canonical/internal design
analogies, Lens 5 owns cross-unit state ownership and layer boundaries, and Lens 7
owns adversarial trust-boundary and security traces.

Lens 2 is briefed without the commit messages on purpose. Knowing the intent makes a
reviewer grade execution against it, which is exactly the anchor that lens exists to
escape.

## How a review works

1. **Resolves the range at the merge base**, never at the base tip, so a base that
   moved since the fork does not show up as reverse changes the branch never made.
   Stacked branches are reviewed as a stack.
2. **Resolves a repo profile** from the tree: the stack, the check commands (from
   repository instructions, the deploy or CI script, or the package manifest), which directories
   ship and which only test, architecture and spec paths, and the per-repo lens
   block described below.
3. **Dispatches the selected reviewers** with a common snapshot and a brief
   for each lens. Isolated reviewers do not see each other's reports.
4. **Accounts for every finding** before the first fix. Each reviewer numbers its
   findings and reports a count, even when clean. The ledger preserves all source
   IDs when reviewers agree. Validation checks report footers, counts, nonempty
   first payload fields and exact ID coverage, not the meaning of each finding.
5. **Synthesizes**: convergent findings first, single-lens findings verified before
   acting, rejections written down with a citation, and an audit of the orchestrator's
   own fix diff hunk by hunk, because the lenses only ever saw the pre-fix code.
6. **Rechecks fixes** with lenses 1, 3 and 6 after behavior or structure changes.
   Cross-package redesigns, new data structures or new files trigger all six
   reviewers. Stop after five rounds or the configured cap.

## Reading a review ledger

File-backed rounds pair `lens-ledger-<review-id>.md` with its `.md.reports`
file in a fresh temporary directory or the configured review-notes directory.
Later rounds insert `-r2`, `-r3`, etc. before `.md` in both filenames. Inline
reviews return an unvalidated ledger in the response without writing files.
Source IDs identify the lens and finding within that round. Use one primary
location: `path:52` or `path:L52-71` for code, `path:FILE` for Lens 2
whole-file scope findings, or `PR-body` for PR descriptions. `OPEN` and `ASKED`
block closure; resolve each row as `FIXED`, `REJECTED-<citation>` or
`DEFERRED-<ticket>`. A deferral needs two extra fields: the limit that makes
it acceptable now and a concrete trigger to revisit it.

```text
F01 | L1-01,L2-01 | Redundant adapter | src/client.py:52 | FIXED
F02 | L2-02 | Linear lookup | src/registry.py:88 | DEFERRED-142 | Registry capped at 32 entries | Dynamic registration enabled
```

Run `scripts/validate-ledger.sh --portable <ledger-file> <ledger-file>.reports`
to check a full orchestrated review. Add `--before-fixes` before the paths to
allow unresolved rows during intake. Use the same profile for both checks.
The validator also accepts existing ledgers that include Lens 7:

| Review | Expected lenses | Profile option |
|---|---|---|
| Portable full | 1–6 | `--portable` |
| Portable focused | 1, 3, 6 | `--followup-no-security` |
| Seven-lens ledger | 1–7 | none |
| Focused ledger with Lens 7 | 1, 3, 6, 7 | `--followup` |

## Making it sharp for your repo

Add a short `## Review lenses` section to applicable repository instructions
such as `AGENTS.md`. The coordinator quotes matching sections verbatim into
reviewer briefs. Include facts that cannot be derived from the tree:

- **Failure classes this codebase has actually shipped**, for lens 3. A hazard list
  earned from real bugs beats anything derived from the stack. Without it, lens 3
  applies the functional checks that hold anywhere: atomicity and ordering,
  generalization and shared-contract assumptions, boundary and partial-failure paths,
  guard coverage (every other reader of what a new guard protects), every invariant a
  new comment claims, and every statement the repo's specs and design docs make about
  the changed code, plus the "can this path fire in production" trace.
- **Where the design vocabulary lives**, for lens 4: the directories holding the
  core types and shared utilities that everything else builds on.
- **Comment forms a lint rule requires**, for lens 6, so it never recommends
  deleting one.

An example from the ESP32 firmware this was written for:

```markdown
## Review lenses

### Lens 3 hazards
Lifetimes and use-after-free of captured `this` in callbacks; ordering hazards
between state lifecycle, callbacks, and the coordinator's `sync()`; single-slot
observers being clobbered (grep *every* registrant, test fixtures included);
behavior differences where polled code was converted to event-driven or vice
versa; bounds and clamping on anything off the wire. A mechanism gated behind a
flag or an init call that nothing under `src/` invokes is dead in production.

### Lens 4 vocabulary
`lib/core/include/state/`, `lib/core/include/device/`, `lib/core/include/wireless/`

### Lens 6 exemptions
`///` Doxygen blocks on public method declarations are required by the style hook.
```

And one for a Django portal with a Discord bot:

```markdown
## Review lenses

### Lens 3 hazards
Every new or changed view carries `@require_permission` or an explicit
`has_permission()` check, and JSON endpoints return a 403 `JsonResponse` rather
than a redirect. Get-then-save on rows the bot and the web process both touch.
Migrations matching the model change. Task-queue rows created with a valid type,
a payload matching the documented schema, and `status="pending"`. Blocking calls
(sync ORM, requests, sleep) inside the bot's event loop. Naive datetimes. A view
with no route in a `urls.py` or a cog nothing registers in `main.py` is dead in
production.

### Lens 4 vocabulary
`web/core/` (models, permissions, utils), the per-app `models.py` and `views/`,
`bot/discord_queue.py`, `bot/cogs/`

### Lens 6 exemptions
Ruff's `ERA` rule already rejects commented-out code; do not spend findings on it.
```

## Using the skills on their own

For a standalone portable pass, ask the agent to read `skills/<name>/SKILL.md`
and apply it to a specific range. This skips orchestration and ledger validation.


## License

MIT. `skills/trimming-bloat/` is derived from
[ponytail](https://github.com/DietrichGebert/ponytail) by Dietrich Gebert, also MIT;
its license is reproduced alongside it.
