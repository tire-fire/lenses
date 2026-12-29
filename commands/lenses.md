---
description: Runs seven concurrent review subagents against a branch diff, ledgers all findings before editing, and runs bounded follow-up passes.
argument-hint: "[base-ref | range] [--followup] (default: upstream base of the current branch)"
---
Read `${CLAUDE_PLUGIN_ROOT}/SKILL.md` and follow that protocol with the current checkout as target, `${CLAUDE_PLUGIN_ROOT}` as `ROOT` and `$ARGUMENTS` as inputs (`followup` aliases `--followup`).
Claude profile: full 1–7 (no validator flag); focused 1,3,6,7 (`--followup`) or 1,3,6 (`--followup-no-security`) per the rule below. Use fresh `Agent` calls (`subagent_type: general-purpose`) in one message. Never run skills inline. Unless user/repo overrides:
- High-tier (`opus` / `pro`): Lens 3 (`checking-correctness`), any fixer agent, and Lens 7 (`auditing-security`) when auth, sessions, credentials, permissions, or trust boundaries are touched.
- Mid-tier (`sonnet` / `flash`): Lenses 1, 2, 4, 5, 6, and Lens 7 when no auth/trust boundary is touched.
Additional Claude lens:
7. `auditing-security`: invoke `lenses:auditing-security` on `<RANGE>` (quoting per-repo Lens 7 trust boundaries verbatim if present).
- On `THREAT_MODEL_DRIFT`, update or bootstrap `THREAT_MODEL.md` / `ARCHITECTURE.md` using the 8-element schema in `lenses:auditing-security`.
- Full follow-up triggers are defined by the shared protocol.
- Otherwise run: Lens 1 (`removing-bandaids`), Lens 3 (`checking-correctness`), Lens 6 (`fixing-comments`), and Lens 7 (`auditing-security`, omit on pure comment/CSS/internal-refactor fixes; may combine Lenses 3 and 7 into one agent on small deltas).
