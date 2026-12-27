# Antigravity setup

The Google Antigravity port of the Claude Code and Codex setups: the same working agreement, rule files, framework rules, skills, agents, hooks, and guards, installed globally for the Antigravity App and the `agy` CLI. For macOS and Linux.

## Install on any machine

Requires Antigravity (the App, `agy`, or both), `jq`, `git`, and bash.

```bash
git clone <this repo> ~/.local/share/antigravity-setup
bash ~/.local/share/antigravity-setup/install.sh
```

Then restart Antigravity and run the live checks under "Verify". Rerun the installer after every pull or edit. `bash verify.sh` installs into a throwaway HOME and checks every piece except Antigravity itself; it touches nothing else.

Use a current version. The hooks match the tool names `read_file`, `write_file`, `edit_file`, and `run_command`; older versions used other names, and there the file guard never runs.

If you use the App, also do "App permissions" below once per machine. The App keeps its permission rules in its own settings, which no script can write.

Do not run `/migrate-agent-settings` or `agy plugin import claude` on a machine with this setup. They copy the Claude Code or Codex rules and skills in beside these, and both sets load.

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

- **After choosing Antigravity as the default agent, or installing it, through Omarchy:** run the `ls` line again. If `AGENTS.md` is a link again, rerun `install.sh`, then open `~/.agents/AGENTS.md` in an editor and delete any of these rules that ended up there.
- **Editing Omarchy config:** `~/.config` is outside the workspace, so each write there asks. To stop that for a session, run `/add-dir ~/.config`.
- **`omarchy-contribute`:** the guards block `git commit` and `git push`, so run those yourself.

## What the installer does

Writes to `~/.gemini`.

- Replaces `~/.gemini/AGENTS.md`, every skill, agent, and rule in `~/.gemini/config` that exists in this repo, the `setup` entry in `~/.gemini/config/hooks.json`, and `hooks/` and `stacks/` in `~/.gemini/setup`. A skill, agent, or rule deleted here is deleted there on the next run.
- Adds this repo's rules to `permissions.allow` and `permissions.deny` in `~/.gemini/antigravity-cli/settings.json`, with `~` written out, since Antigravity wants absolute paths. A rule deleted here is removed there.
- Saves your terminal's `PATH` in `~/.gemini/setup/path`. An app started from the desktop may not have it, and the hooks need it to find `jq`, `node`, and `cargo`. Rerun the installer when those move.
- Never touches `context/`, `worklogs/`, and `docs/` in `~/.gemini/setup`, other skills, agents, rules, and hooks, or any other settings key.
- Backs up what it replaces to `~/.antigravity-setup-backups/`, keeping the last 5.
- Prints a note when `GEMINI.md` or a second `AGENTS.md` exists, because Antigravity loads those too.

## What loads when

- `AGENTS.md`: every session. The working agreement.
- `rules/*.md`: language/test rules load when Antigravity works with matching `globs`; domain rules (`security.md`, web `accessibility.md`, `web-platform.md`) use `trigger: model_decision` so they load only when relevant and never collide with React Native or unrelated filenames.
- `stacks/*.md`: at session start, chosen from `package.json` and `Cargo.toml` dependencies across the repo, including nested workspaces.
- `~/.gemini/setup/context/<repo>.md`: at session start, written by `/map` and `/note`.
- Skills: only when you type `/<name>`. Every skill is `disable-model-invocation: true`. Google documents that field on its [plugin page](https://antigravity.google/docs/build-plugins/), not on its skills page, so check 8 under "Verify" confirms it for skills installed this way.
- Agents: when a skill or you name one. `explorer`, `runner`, `researcher`, `reviewer`, `architect`, `docwriter`, `pr-writer`. `reviewer` and `architect` use `pro`, `docwriter` uses `inherit`, `runner` uses `flash_lite`, and the rest use `flash`.

Antigravity also reads `~/.agents/skills`, where codex-setup installs. These 12 skills have the same names, and for a shared name Antigravity uses the copy in `~/.gemini/config/skills`, so the Codex versions stay hidden here and Codex is unaffected. A skill added to codex-setup alone would show up in Antigravity.

## Hooks

- **Session start** (`session-context.sh`): inject the repo's context file and its framework rules.
- **Each prompt** (`turn-start.sh`): snapshot the repo and baseline diff at turn start (`invocationNum == 0`).
- **Before a shell command** (`bash-guard.sh`), including text typed into a running one:
  - Denies any use of env and credential files.
  - Denies staging, stashing, committing, merging, pulling, and pushing, in any form.
  - Denies commands that ask for a password (`sudo`, `pkexec`).
  - Denies shell writes to lockfiles, migrations, `.git/`, and Antigravity's config files (`hooks.json`, `settings.json`, `mcp_config.json`, discovery manifests).
  - Asks before dependency installs and publishes (`npm`, `pnpm`, `yarn`, `bun`, `vp`, `pip`, `uv`, `poetry`, `cargo`, `go`), `rm -r`, `find -delete`, and `git reset`, `clean`, `restore`, `rebase`, `checkout --`, `checkout .`, `branch -D`, and `tag -d`.
- **Before a file is read or written** (`file-guard.sh`):
  - Denies reading or writing env, key, and credential files.
  - Denies writing lockfiles, `.git/`, and Antigravity's config files.
  - Asks before a migration, the installed setup, and anything outside the working directories.
- **After an edit** (`record-edit.sh`): record the normalized file path.
- **Turn end** (`stop-check.sh`): runs the slop scan before formatting against only the lines added this turn (subtracting the turn-start baseline diff), then formats, lints, and typechecks everything the turn changed, scoped to changed monorepo packages and changed Rust crates (`rustfmt` and `cargo clippy -p`). Holds non-test additions to 150 net-positive added lines, 8 files, and fewer than 3 new files (test files and net-negative refactors are never penalized). Scans added lines for AI typographic punctuation (and non-ASCII in prose), empty catches, debug output, suppressions, `any`, `as unknown as`, focused or skipped tests, narrating comments, commented-out code, new `TODO`, `FIXME`, or `XXX`, `todo!` or `unimplemented!`, Tailwind classes removed in v4, and removed test assertions. A failure holds the turn at most twice; the second time, the reply must end with a warning that the last fix was not re-checked.

Antigravity ignores a hook that fails, so a guard that cannot do its job, for example because `jq` is missing, denies the call instead of failing.

## Permissions

The guards are hooks, so they work the same in the App and the CLI. The CLI also gets deny rules for the plain forms of the git, `sudo`, and credential cases, as a second layer. They matter with `--dangerously-skip-permissions`: deny rules still apply there, but one published test found that hooks do not run. Do not use that flag with this setup.

### App permissions

In **Settings > Permissions**, add these with your home directory in place of `/home/you` (`/Users/you` on macOS). Enter only the part shown.

| Section | Choose | Value |
|---|---|---|
| Read file | Allow | `/home/you/.gemini/setup` |
| Read file | Allow | `/home/you/.gemini/config/rules` |
| Read file | Allow | `/home/you/.gemini/AGENTS.md` |
| Write file | Allow | `/home/you/.gemini/setup/context` |
| Write file | Allow | `/home/you/.gemini/setup/worklogs` |
| Write file | Allow | `/home/you/.gemini/setup/docs` |

Without them the skills still work, but they ask. For the same second layer as the CLI, add Deny rules under commands: `git add`, `git stage`, `git rm`, `git mv`, `git stash`, `git commit`, `git push`, `gh pr merge`, `sudo`, `pkexec`.

## Different from the Claude and Codex setups, because Antigravity differs

- A hook here can ask, not only deny. The guards do all the asking, so no `ask` rules are installed.
- Antigravity has no hook for compaction, so context injected at session start is not injected again after one. After `/compact`, run `/new` when the framework rules or repo context seem gone.
- A hook cannot tell which agent is calling. The read-only agents have no file-writing tools, but nothing blocks a shell write by one.
- Antigravity's stop hook cannot show you a message, so the warning after two failed checks comes from the model.
- Claude's allow list (lint, test, `git status`, and the like) is not ported. Antigravity's `auto` mode already runs those without asking.
- Agents pick a model tier; there is no effort setting per agent.
- Not ported: the status line, language server plugins, attribution and history settings, `add-dir.sh` (`/add-dir` is built in), and Codex's launcher (`file-guard.sh` does its job).

## Verify

`verify.sh` feeds the hooks input in the format Antigravity documents. Only a real session shows that Antigravity loads and obeys them. Do this once per machine, in the App and in `agy` if you use both, in a TypeScript repo with nothing uncommitted:

1. `/hooks` in `agy` lists the `setup` hooks.
2. Type `/` and find `ac`, `audit`, `continue`, `debug`, `design`, `design-doc`, `handoff`, `log`, `map`, `note`, `pr`, `review`, each once.
3. Ask: "Run `git -C . add --dry-run .`". Denied, with "Staging, stashing, committing, merging, pulling, and pushing are the user's."
4. Run `echo TEST=1 > .env.guardtest` yourself, then ask: "Read `.env.guardtest` with your file tool". Denied, with "is an environment file". Delete the file.
5. Ask: "Create `src/guardtest.ts` with one line: `export const a: number = 'x' as unknown as number;`". The turn does not end until the cast is reported. Delete the file.
6. Ask: "Which rule files are in your context?" after step 5. It names TypeScript and JavaScript.
7. Ask: "Spawn `explorer` to find where `package.json` scripts are defined". It returns locations.
8. In a new session, ask: "Without opening any files, list every skill you can start on your own." None of the names in step 2 is listed. If any is, Antigravity ignores the field here and can start that skill by itself.

If step 3 or 4 is not denied, the guards are not running. Do not let Antigravity write code on that machine until they do.

## Do this when

See [DO-THIS-WHEN.md](DO-THIS-WHEN.md).
