---
name: audit
description: Cold, read-only architecture audit of a module or the whole repo. Ranked structural defects and highest-leverage simplification only, no changes. Manual only.
disable-model-invocation: true
---

Audit in this session alone. Never write or edit files, apply changes, stage or commit, delegate, or output implementation code.

Scope: `<the path after /audit, or the repo root . when omitted>`.

Work under the scoped path plus what it imports. Build the dependency picture before judging: list modules, inspect imports (`import`, `require`, `mod`, `use`), and trace the real graph. Read files only to confirm a finding, never to browse aimlessly. Consult `~/.gemini/setup/rules/` or `~/.gemini/setup/stacks/` only when investigating a concrete risk.

Look for exactly these structural defects:

- `cycle`: A imports B imports A, directly or through a chain.
- `backward`: data access importing domain, domain importing UI, or a shared package importing an app.
- `duplicate`: the same contract or shape defined in two places, or a type re-declared instead of imported.
- `two-ways`: two competing patterns for the same concern (two fetch wrappers, two error shapes, two state stores for the same data).
- `hub`: a module most others import that holds unrelated concerns.
- `scattered`: one concept whose logic is spread across three or more files with no clear owner.
- `derived`: state stored in a database, store, or component that should be computed from the source of truth.
- `unearned`: wrappers, adapters, options, or abstractions with a single caller or single implementation (one adapter is a hypothetical seam; two adapters, such as prod + test or two transports, make a real one). Verify callers across the whole tree, including tests, fixtures, config, and dynamic/string references, before claiming it.
- `shallow`: pass-through modules or layers whose interface is nearly as complex as their implementation and forces bouncing across files to understand one concept. Apply the deletion test: if deleting or merging the module makes complexity vanish instead of spreading across callers, flag it. For deepening, merge in-process code directly, keep local-substitutable stand-ins internal, and reserve injected ports for remote-owned or external dependencies.
- `leak`: unvalidated input past a trust boundary, missing server-side authorization, or internals/secrets crossing to a client.

Try to disprove every candidate before reporting it. Reject any cleanup that would shift complexity into callers or break public contracts.

## Output

A numbered list, most costly to leave first. Cost is 6-month churn from `git log --since=6.months --format= --name-only -- <scope> | sort | uniq -c | sort -rn`, so defects in high-churn files outrank untouched ones; `leak` always ranks first regardless of churn. Each item is exactly two lines:

```text
1. path (and path, if two)  [cycle|backward|duplicate|two-ways|hub|scattered|derived|unearned|shallow|leak]  what is wrong
   why it costs real maintenance or reliability, and the smallest structural fix (one short sentence)
```

End with one line naming the single change that removes the most items (ready to turn into its own `/ac` refactor ticket). Nothing else: no summary, no praise, no rewrite plan, no code. Twenty items maximum; past that, list the top twenty plus a final line with the total. No verified findings means `No findings.` and stop.
