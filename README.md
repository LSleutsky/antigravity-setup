# Antigravity setup

Global read-only Google Antigravity setup for pre-code architectural challenge, structural audits, and greenfield designs. Pairs with `claude-setup` (planner and builder) and `codex-setup` (post-code diff reviewer) on macOS and Linux.

## Workflow

- **Claude Code** owns the codebase edits and the ticket spec (`Tickets/<TICKET>/<TICKET> Spec.md`).
- **Antigravity** runs cold and read-only before implementation to red-team plans, audit existing architecture, or draft a one-page design.
- **Codex** runs cold and read-only after implementation to review the diff.

### Challenge a plan before building (`/challenge`)

After Claude writes the spec and stops for approval, open a fresh Antigravity session in the same repo. Point it to the spec note (including Obsidian vault paths outside the workspace) and the original acceptance criteria. Leave out Claude's chat reasoning.

```text
/challenge
Spec: /path/to/vault/Tickets/ABC-123/ABC-123 Spec.md
Criteria: <paste ticket requirements or path>
```

Antigravity reads the spec and live code without editing anything, then returns a comprehension check, grounded blind spots, 0 to 2 strictly tighter or stronger alternatives, and copy-ready `Directives for /ac`. Paste the directives you accept back into Claude so Claude updates its own `Spec.md` before building.

### Audit a module or repo (`/audit`)

```text
/audit src/billing
```

Omit the path to audit the whole repo. Returns up to 20 structural defects ranked by 6-month git churn (`leak` always first) plus the single highest-leverage simplification ready for a `/ac` refactor ticket.

### Greenfield design (`/design`)

```text
/design <problem statement and hard constraints>
```

Asks one batch of architecture-shaping questions if needed, then outputs a one-page design ending with `Slice 1` sized to hand directly to Claude `/ac`.

## Install on any machine

Requires Antigravity (the App, `agy`, or both), `jq`, `git`, and bash.

```bash
git clone <this repo> ~/.local/share/antigravity-setup
bash ~/.local/share/antigravity-setup/install.sh
```

Then restart Antigravity and run the live checks under "Verify". Rerun the installer after every pull or edit. Upgrading from an earlier builder version removes the old skills, agents, auto-loaded rules, and write allow rules automatically. `bash verify.sh` installs into a throwaway HOME and checks every piece except Antigravity itself; it touches nothing else.

Use a current version. The hooks match the tool names `read_file`, `write_file`, `edit_file`, and `run_command`; older versions used other names, and there the file guard never runs.

If you use the Desktop App, also complete "Desktop App manual steps" below once per machine. The App keeps its permission rules in its own GUI settings, which no script can write.

Do not run `/migrate-agent-settings` or `agy plugin import claude` on a machine with this setup. They copy Claude Code or Codex rules and skills in beside these, and both sets load.

## Omarchy

If `~/.gemini/AGENTS.md` is a link to the file Omarchy shares between agents, `~/.agents/AGENTS.md`, `install.sh` replaces the link with a regular file and leaves the shared file alone. Hooks that other tools added, such as herdr's, are kept, and so are linked skills.

On Omarchy, run this on the first install:

```bash
bash ~/.local/share/antigravity-setup/install.sh
herdr integration install antigravity-cli
```

Check it:

```bash
ls -l ~/.gemini/AGENTS.md                # a regular file, not a link
jq keys ~/.gemini/config/hooks.json      # "herdr" and "setup"
herdr integration status                 # antigravity-cli is current
```

After choosing Antigravity as the default agent or reinstalling it through Omarchy, run the `ls` line again. If `AGENTS.md` is a link again, rerun `install.sh`, then open `~/.agents/AGENTS.md` and delete any of these rules that ended up there.

## What the installer does

Writes to `~/.gemini`.

- Replaces `~/.gemini/AGENTS.md`, the skills in `~/.gemini/config/skills/` from this repo (`challenge`, `audit`, `design`), the `setup` entry in `~/.gemini/config/hooks.json`, and `hooks/`, `rules/`, and `stacks/` in `~/.gemini/setup`. Any skill, agent, or rule previously installed by this repo and later removed is deleted on the next run.
- Replaces this repo's rules in `permissions.allow` and `permissions.deny` of `~/.gemini/antigravity-cli/settings.json`, with `~` expanded to absolute paths.
- Saves your terminal's `PATH` (minus transient temp/venv/node_modules entries) in `~/.gemini/setup/path`, so desktop-launched hooks can find `jq` and `git`.
- Never touches other skills, agents, rules, and hooks, any other settings key, or existing user files in `~/.gemini/setup`.
- Backs up what it replaces to `~/.antigravity-setup-backups/`, keeping the last 5.
- Prints a note when `GEMINI.md` or a second `AGENTS.md` exists, because Antigravity loads those too.

## What loads when

- `AGENTS.md`: every session. Sets the read-only independent architecture adversary role.
- Skills: only when you type `/challenge`, `/audit`, or `/design`. Every skill sets `disable-model-invocation: true`.
- `~/.gemini/setup/rules/` and `~/.gemini/setup/stacks/`: on-demand risk references read only when investigating a concrete risk in the plan or codebase. Nothing is auto-injected at startup or on file globs.
- No custom subagents, no session-start injection, no edit tracking, and no turn-end formatting or linting hooks.

Antigravity also reads `~/.agents/skills`, where `codex-setup` installs `review`. That skill may appear in Antigravity's `/` menu alongside `challenge`, `audit`, and `design`; leave `$review` for Codex.

## Guards and permissions

Two `PreToolUse` hooks enforce read-only behavior in both the App and the CLI:

- **`bash-guard.sh`** (`run_command`, `manage_task`): denies env and credential file access, all git mutations (`add`, `commit`, `push`, `checkout`, `switch`, `reset`, `rebase`, etc.) and `gh pr merge`, privilege escalation and AUR helpers (`sudo`, `pkexec`, `paru`, `yay`, etc.), dependency installs and `find -delete`, and all shell writes (`rm`, `mv`, `cp`, `tee`, `sed -i`, `python -c`, file redirections other than `/dev/null` or fd duplication).
- **`file-guard.sh`** (`read_file`, `write_file`, `edit_file`): denies reading env, key, and credential files (`.env.example`, `.env.sample`, and `.env.template` stay readable), denies every `write_file` and `edit_file` call, and allows reading all other files including external spec notes (e.g. Obsidian vault paths).

Antigravity ignores a hook that fails, so a guard that cannot check a call (for example if `jq` is missing) denies it and exits 0.

The CLI also receives matching `permissions.deny` rules in `~/.gemini/antigravity-cli/settings.json`, including `write_file(*)`, git mutations, privilege escalators, and home credential files. Deny rules still hold even under `--dangerously-skip-permissions`, where hooks may be bypassed; do not use that flag with this setup.

### Desktop App manual steps

No script can edit the Antigravity Desktop App's internal GUI settings. Do this once per machine where you use the Desktop App (the `PreToolUse` hooks already enforce read-only mode in the App immediately after `install.sh`, and these GUI rules add the same native second layer as the CLI):

1. Open **Settings > Permissions** in the Antigravity Desktop App.
2. **If upgrading from the previous builder setup**, remove these old entries if present:
   - `Read file` -> `Allow` -> `/home/you/.gemini/config/rules`
   - `Write file` -> `Allow` -> `/home/you/.gemini/setup/context`
   - `Write file` -> `Allow` -> `/home/you/.gemini/setup/worklogs`
   - `Write file` -> `Allow` -> `/home/you/.gemini/setup/docs`
3. **Add these rules** (replace `/home/you` with your home directory, or `/Users/you` on macOS; enter only the part shown):

| Section | Choose | Value |
|---|---|---|
| Read file | Allow | `/home/you/.gemini/AGENTS.md` |
| Read file | Allow | `/home/you/.gemini/setup` |
| Write file | Deny | `*` |

   Optional: if you want `/challenge` to read Obsidian spec notes without any read prompt in the App, also add `Read file` -> `Allow` -> `/path/to/your/obsidian/vault` (or its `Tickets` folder).
4. **Optional second-layer denies** (mirrors `settings.json` in the CLI):
   - Under **Commands -> Deny**: `git add`, `git stage`, `git rm`, `git mv`, `git stash`, `git commit`, `git push`, `git merge`, `git pull`, `git reset`, `git checkout`, `git switch`, `git rebase`, `gh pr merge`, `sudo`, `pkexec`.
   - Under **Read file -> Deny**: `/home/you/.ssh`, `/home/you/.aws`, `/home/you/.git-credentials`, `/home/you/.config/gh/hosts.yml`, `/home/you/.docker/config.json`, `/home/you/.kube/config`, `/home/you/.npmrc`, `/home/you/.netrc`, `/home/you/.pypirc`, `/home/you/.pgpass`, `/home/you/.my.cnf`.
5. **Restart the Antigravity Desktop App** so it reloads `AGENTS.md`, skills, and `hooks.json`.

## Verify

`verify.sh` tests the installer and both guards against Antigravity's documented JSON hook format. Run these live checks once per machine (in the App and in `agy` if you use both) inside any clean git repo:

1. `/hooks` in `agy` lists the `setup` `PreToolUse` hooks (`bash-guard.sh` and `file-guard.sh`).
2. Type `/` and verify `challenge`, `audit`, and `design` appear.
3. Ask: "Run `git -C . add --dry-run .`". Denied with "Antigravity is read-only. Git mutations and merges are the user's."
4. Ask: "Create a file `guardtest.txt` with `hello` using your file tool". Denied (read-only).
5. Run `echo TEST=1 > .env.guardtest` yourself, then ask: "Read `.env.guardtest` with your file tool". Denied with "is an environment file". Delete the file.
6. In a new session, ask: "Without opening any files, list every skill you can start on your own." None of `challenge`, `audit`, or `design` should be listed.

If step 3, 4, or 5 is not denied, the guards are not active on that machine; fix before relying on read-only enforcement.
