---
name: trimming-bloat
description: Reviews code for over-engineering, dead code, reinvented stdlib/platform features, and speculative abstractions. Use when checking what can be deleted, inlined, or shrunk.
---
Internal gates (both scope and leanness passes; do not print):
1. What breaks in production if this change disappears? Trace consumers, including indirect registrations and public contracts. If nothing needs the behavior, prefer deletion over rewriting.
2. Otherwise stop at the first sufficient replacement: existing repo primitive → standard library → native platform feature → existing dependency → smallest readable implementation. Prefer a clear loop over a dense one-liner. Drop suggestions that just move complexity to callers.
3. Prove equivalent behavior across callers, including invalid inputs, errors, ordering and side effects. Preserve validation, error handling, authorization, secret handling, accessibility and user-facing polish. Only remove redundant mechanisms when you can name what still provides the guarantee. If uncertain, drop the finding.
Do not apply edits; output ONLY one line per complexity/over-engineering finding (no preamble, summary, or code blocks), or `Clean.`:
`<file>:L<line>: <delete|reuse|stdlib|native|yagni|shrink>: <what>. <replacement>.`
Tags:
- `delete:` dead code, unused flexibility, speculative feature. Replacement: `Nothing replaces it.`
- `stdlib:` hand-rolled stdlib construct. Name the stdlib function.
- `native:` dependency or code duplicating a platform feature. Name the feature.
- `yagni:` single-implementation abstraction, unset config, single-caller layer. Inline it.
- `reuse:` existing repo primitive or installed dependency. Name it.
- `shrink:` simpler equivalent logic. Show the readable replacement.
Examples:
- `report.py:L12-18: reuse: duplicate CSV quoting. Use export.quote_field; same delimiter, escaping and null policy.`
- `date.js:L4: native: moment.js imported for one format call. Intl.DateTimeFormat, 0 deps.`
- `repo.py:L88: yagni: AbstractRepository with one implementation. Inline it until a second one exists.`
- `client.py:L52-71: delete: unused private retry wrapper; no callers or registrations. Nothing replaces it.`
- `util.py:L30-44: shrink: loop copies a list of two-tuples into a fresh dict, last value per key wins. dict(pairs).`
Rules:
- Out of scope (drop silently): correctness bugs, security, performance. Never flag tests or `assert` checks for deletion.
