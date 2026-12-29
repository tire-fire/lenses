# lenses

A Claude Code plugin that reviews a branch with seven independent reviewers instead of
one, then makes the orchestrator write every finding down before it fixes anything.

Each lens is a fresh-context subagent that sees the diff and nothing else: not your
reasoning, not the other lenses, and in one case not even the commit messages. They
run concurrently, they report, and the orchestrator ledgers every finding with a
disposition before the first edit. Two lenses reaching the same conclusion from
different directions is the strongest signal the process produces, and the ledger is
what stops single-lens findings from evaporating.

## The seven lenses

| # | Lens | Question it asks | Skill |
|---|------|------------------|-------|
| 1 | removing-bandaids | What intra-unit accidental complexity (timing loops, dead transitions, local band-aid guards, shallow wrappers) can be removed so the code does its job directly? | bundled |
| 2 | trimming-bloat | What breaks if this file's changes disappear? If the behavior is needed, can a repo primitive, standard library, platform feature, existing dependency or simpler implementation preserve it, including failure behavior? | bundled (MIT, derived from ponytail by Dietrich Gebert) |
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

## Install

```
claude plugin marketplace add tire-fire/lenses
claude plugin install lenses@lenses
```

Then, in any repo:

```
/lenses                  # review the current branch against its upstream base
/lenses main             # review against a base ref (merge-based automatically)
/lenses abc123..HEAD     # review an explicit range
/lenses --followup       # focused follow-up pass (removing-bandaids, checking-correctness, fixing-comments, + auditing-security when security surfaces changed) after applying ledger fixes
```

## What the command does

1. **Resolves the range at the merge base**, never at the base tip, so a base that
   moved since the fork does not show up as reverse changes the branch never made.
   Stacked branches are reviewed as a stack.
2. **Resolves a repo profile** from the tree: the stack, the check commands (from
   `CLAUDE.md`, the deploy or CI script, or the package manifest), which directories
   ship and which only test, whether an architecture document or threat model
   (`THREAT_MODEL.md` / `ARCHITECTURE.md`) exists, and the per-repo lens block
   described below. Every lens is briefed from the same profile.
3. **Launches all seven lenses in one message**, each as a `general-purpose` subagent
   with the skill it needs and a brief written for that lens.
4. **Accounts for every finding** before the first fix. Each reviewer numbers its
   findings and reports a count, even when clean. The ledger preserves all source
   IDs when reviewers agree. Validation checks report footers, counts, nonempty
   first payload fields and exact ID coverage, not the meaning of each finding.
5. **Synthesizes**: convergent findings first, single-lens findings verified before
   acting, rejections written down with a citation, and an audit of the orchestrator's
   own fix diff hunk by hunk, because the lenses only ever saw the pre-fix code.
6. **Runs a focused follow-up pass on Round 2+** (`removing-bandaids`, `checking-correctness`,
   `fixing-comments`, plus `auditing-security` whenever the fixes touched auth, routes, input
   validation, templates/DOM, subprocess/storage/network calls, or credentials) after
   applying a round's ledger fixes, hunting fix-induced regressions, leftover
   transition scaffolding, and newly written or invalidated comments (unless the fixes
   reshaped cross-package architecture or introduced new types/files, in which case
   all seven lenses run again). A follow-up is required whenever the fixes changed
   behavior or structure, and the loop stops once a round finds only names and wording.

## Reading a review ledger

Each round pairs `/tmp/lens-ledger-<branch>.md` with its `.md.reports` file.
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

Run `scripts/validate-ledger.sh <ledger-file> <ledger-file>.reports` to check
closure. Add `--before-fixes` to allow unresolved rows during intake. For a
focused pass add `--followup` (lenses 1, 3, 6, 7) or `--followup-no-security`
(1, 3, 6). Full rounds expect all seven.

## Making it sharp for your repo

The command works on any codebase as-is. What makes it sharp is a short
`## Review lenses` section in your repo's `CLAUDE.md`, which the orchestrator quotes
verbatim into the matching lens briefs. It holds the things that cannot be derived
from the tree:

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
- **Trust boundaries and privilege invariants**, for lens 7, when the repo has
  domain-specific auth, credential delegation, or sandboxing rules beyond the default
  five security surfaces (or point lens 7 at `THREAT_MODEL.md` / a `## Threat model`
  section in `ARCHITECTURE.md`; lens 7 will also flag `THREAT_MODEL_DRIFT` when a PR
  adds or changes a trust boundary without updating it).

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

The seven bundled skills are ordinary Claude Code skills and work outside the
command: `lenses:removing-bandaids`, `lenses:trimming-bloat`,
`lenses:checking-correctness`, `lenses:reshaping-latent-design`,
`lenses:evaluating-architecture`, `lenses:fixing-comments`,
`lenses:auditing-security`. Each is advisory: it diagnoses and proposes (and
`lenses:auditing-security` can also bootstrap or update a repository's concise
`THREAT_MODEL.md`), and the human decides.

## License

MIT. `skills/trimming-bloat/` is derived from
[ponytail](https://github.com/DietrichGebert/ponytail) by Dietrich Gebert, also MIT;
its license is reproduced alongside it.
