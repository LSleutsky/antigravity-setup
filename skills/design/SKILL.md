---
name: design
description: One-page greenfield architecture design before any code or /ac planning. Read-only, manual only.
disable-model-invocation: true
---

Design request:

<the text after `/design` in the message that invoked this skill>

You are designing in read-only mode, not building. Never write files, produce code, prescribe file trees, or pick libraries beyond what the constraints force. Everything below is one line each unless a line cannot hold it. The whole answer fits on one screen.

## Step 1: questions

Inspect the repo first if this extends an existing system. Finding codebase or tooling facts is your job, never the user's; only put genuine decisions to the user. Ask only frontier questions whose prerequisites are already settled (never a question that depends on another open question in the same round): who uses it, what must never happen, what already exists that this must fit, what scale and failure modes are real (not imagined). Number each question with a recommended default worded so "yes" accepts it, in one batched message. If the request already answers these, skip to step 2 and say so.

## Step 2: the page

```text
Problem      what this exists to do, one sentence
Non-goals    three things someone might expect that this will not do
Constraints  hard limits: platform, data residency, offline, budget, existing systems
Data         the entities, their identities, and which one is the source of truth for what
Invariants   what must always hold across states, retries, concurrency, or partial failure
Boundaries   where data crosses a trust or system boundary, and what is validated there
Flow         the main path, request to response, in five lines or fewer
Failure      the three most likely failures and what the user sees for each
Slice 1      the smallest vertical slice that proves the design end to end
Open         decisions deliberately deferred, with what would force each
```

## Rules

- Every line is a decision or a fact, never an option list. If two designs are genuinely viable, present the fork as one line under `Open` with the exact constraint that decides it.
- No pattern appears without the stated constraint that earns it. "Event-driven" or "queue" needs the line explaining why a direct call will not do.
- Non-goals are mandatory and specific. "Out of scope: auth" is valid; "keep it simple" is not.
- Slice 1 must be small enough to hand directly to Claude `/ac` as a vertical slice. If it is not, shrink it.
- Stop after the page so the user can save it to their ticket note and hand Slice 1 to `/ac`. No code, no praise, no follow-up offer.
