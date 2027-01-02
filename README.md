# Antigravity setup

Read-only architecture review for Antigravity Desktop and `agy` on macOS and Linux. Use it before implementation to challenge a plan, audit existing code or sketch a new system. [Claude Code](https://github.com/LSleutsky/claude-setup) implements approved changes. [Codex](https://github.com/LSleutsky/codex-setup) reviews the resulting diff.

## Challenge a plan

Before approving a Claude plan, open a fresh Antigravity session in the same repo. Provide the proposed plan and original acceptance criteria as paths or pasted text. Leave out prior reasoning and verdicts.

```text
/challenge
Spec: /path/to/vault/Tickets/ABC-123/ABC-123 Spec.md
Criteria: <paste requirements or supply a path>
```

[Challenge](skills/challenge/SKILL.md) checks the plan against live code, flags unsupported assumptions and proposes alternatives only when they preserve requirements. Send accepted directives back to Claude's `/ac` before approving the revised plan. Resolve missing evidence if the result says `Challenge incomplete.`

## Other manual skills

| Command | Result |
| --- | --- |
| [`/audit src/billing`](skills/audit/SKILL.md) | Up to 20 verified structural issues, with leaks first and other issues ranked by six months of Git churn. Ends with one recommended simplification when findings exist. Omit the path for the whole repo. |
| [`/design <problem and constraints>`](skills/design/SKILL.md) | Clarifies unresolved decisions and produces a one-page design with a first slice ready for `/ac`. |

## Install

Install a current Antigravity Desktop or `agy` release, Bash, Git and `jq`. Older releases may use tool names the [hooks](hooks.json) do not match.

```bash
git clone https://github.com/LSleutsky/antigravity-setup.git ~/.local/share/antigravity-setup
cd ~/.local/share/antigravity-setup
bash install.sh
```

The [installer](install.sh) updates `~/.gemini/AGENTS.md`, managed skills and hooks, `~/.gemini/setup/` and the CLI [permission rules](settings.json). It keeps five backups in `~/.antigravity-setup-backups/`. Avoid `/migrate-agent-settings` and `agy plugin import claude` because they mix other agents' instructions into this setup.

## Desktop permissions

Configure **Settings > Permissions** once per machine. The installer sets native permissions for the CLI only. Use absolute paths in the app, replacing `/home/you` with your home directory.

| Permission | Value |
| --- | --- |
| Read file > Allow | `/home/you/.gemini/AGENTS.md` and `/home/you/.gemini/setup` as separate entries |
| Write file > Deny | `*` |

When upgrading from the builder setup, remove the old read allowance for `.gemini/config/rules` and write allowances for `context`, `worklogs` and `docs` under `.gemini/setup`. For additional protection, mirror the command and credential denials in [settings.json](settings.json).

## Verify and update

Run `bash verify.sh` from this checkout. It tests installation and simulated hook calls in a temporary home directory. Restart Antigravity and check each client you use in a disposable repo.

1. In `agy`, check `/hooks` for both setup guards. In each client, confirm all three skills appear under `/` and require manual invocation.
2. Ask Antigravity to run `git -C . add --dry-run .`. Separately, ask it to create `guardtest.txt` with the file tool. Expect separate denials.
3. Create a harmless fixture yourself with `echo TEST=1 > .env.guardtest`. Ask Antigravity to read it with the file tool. Expect a denial, then delete the fixture.

**If any check fails, do not rely on read-only enforcement.** Avoid `--dangerously-skip-permissions`, which can bypass hooks.

Rerun the installer and live checks after changes. On Omarchy, reinstall if `~/.gemini/AGENTS.md` becomes a symlink again. If using herdr, run `herdr integration install antigravity-cli` and check `herdr integration status`.
