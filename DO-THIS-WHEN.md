## Setup

| When | Why | Command |
|---|---|---|
| New machine | Build `~/.gemini` from this repo | `git clone <repo> ~/.local/share/antigravity-setup && bash ~/.local/share/antigravity-setup/install.sh` |
| New machine, or after an Antigravity update | Only a real session proves the guards run | the live checks in `README.md`, under Verify |
| New machine with the App | The App keeps its own permission rules | `README.md`, under App permissions |
| After any edit to this repo | Push the change to `~/.gemini` | `bash install.sh` (or `/skills reload` in `agy` for skill-only edits) |
| `node`, `jq`, or `cargo` moved | The hooks use the `PATH` saved at install | `bash install.sh` |
| Something seems ignored | See what loaded | `/hooks` `/skills` `/permissions` `/context` |

## Repo

| When | Why | Command |
|---|---|---|
| First session in a repo | Learn it once, store it outside the repo | `/map` or `/map <facts Antigravity cannot see>` |
| Repo changed shape | Refresh the map; notes survive | `/map` |
| Learned something durable | One line into the context file | `/note <fact>` |
| End of session | Record done, decided, encountered, open | `/log` or `/log <focus>` |
| A feature landed, or a TDD is due | Regenerate the design doc from the code | `/design-doc` |

## Work

| When | Why | Command |
|---|---|---|
| Starting a ticket | Plan, phases, one commit message each, tagged with the ticket | `/ac ABC-123 ticket: <paste criteria>` |
| Claude or Codex wrote the code | A cold read by a different model, approve fixes by number | open the repo in Antigravity on that branch, `/review` |
| Before a PR with more than one `/ac` phase, or a branch not built with `/ac` | Cold defect review of everything since the default branch | `/review` |
| Writing the PR | Short human description, diff stays out of context | `/pr` |
| A bug, no ticket | Fix by sequence, not by guessing | `/debug <symptom, trace, file>` |
| Hard bug, race condition, or subtle algorithm | Iterative multi-agent implement, challenge, and verify loop | `/boost <problem>` |
| Wide task across independent packages or files | Parallel workers + verifier on a shared board | `/swarm <task>` |
| Quick question mid-task | Ask without derailing the task | `/btw <question>` |
| Need deeper or faster reasoning mid-session | Tune thinking budget without switching tasks | `/effort` |
| Inspect current changes in `agy` | Fast terminal diff view | `/diff` |
| Need a fact from docs or the web | Sourced claims only, pages stay out of your session | ask; `researcher` runs it |

## Stopping and resuming

| When | Why | Command |
|---|---|---|
| Day ends mid-plan, or a phase is committed and context is past 50% | Write everything the next session needs | `/continue <path>` |
| Mid-phase, context nearly full, and `/continue` is not practical | `AGENTS.md` says what the summary must keep | `/compact`, plus anything unusual to keep |
| Try a risky or speculative approach | Branch the session without polluting the main thread | `/fork` (then `/resume` to return) |
| Next session | Pick up at the exact next action, no questions | `/ac <paste the Continue document>` |
| Antigravity must write to another folder this session | Approve the prompt once, or unlock the folder | approve, or `/add-dir <path>` |

## Across repos

| When | Why | Command |
|---|---|---|
| Need facts from another repo | `explorer` reads it; code stays out of your session | ask, naming the repo |
| Ticket needs a change elsewhere | One standalone handoff per repo, contract verified in that repo | `/handoff`, then in each repo `/ac <paste>` |

## Decisions

| When | Why | Command |
|---|---|---|
| Unclear or high-stakes requirements | One-question-at-a-time interview before design or code | `/grill-me <idea>` |
| Greenfield | One-page design with invariants; slice 1 goes to `/ac` | `/design <what you want>` |
| A module has absorbed several tickets, or you inherit a repo | Cold look at the shape, not a diff | `/audit [path]` |

## Corrections

| When | Why | Command |
|---|---|---|
| Same correction twice in a session | Context is polluted with failed attempts | `/clear`, then `/ac` again plus one line on what not to do |
| Antigravity went the wrong way once | A correction leaves the failed attempt in context | `/rewind` in `agy`, then rephrase; check `git status` afterwards |
| Wrong everywhere, not just this repo | The rule belongs to you, not the repo | one sentence in `AGENTS.md` or the matching `rules/` file, `bash install.sh`; make the same change in claude-setup and codex-setup |
| A new JS or TS house convention | Lives with the language rules | a bullet under `## Conventions` in `rules/javascript.md`, `bash install.sh` |
