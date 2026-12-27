#!/usr/bin/env bash
# PreToolUse hook (run_command, and manage_task, which can type into a running command). Covers what file-guard.sh cannot see inside a shell command:
#
#   Denied:
#   - Any use of a real env file or a credential file (npmrc, netrc, envrc, git and gh credentials, docker and kube configs, ~/.ssh, ~/.aws, pem and p12 files, SSH keys), and shell writes to lockfiles, migrations, .git internals and Antigravity's hooks.json and settings.json.
#   - Git commands that stage, stash, commit, or push, including the ones that commit under another name (merge, pull, revert, cherry-pick, am) and ones behind global options or a wrapper (`git -C . commit`, `bash -c "git push"`), and `gh pr merge`.
#   - Commands that ask for the user's password (`sudo`, `pkexec`, `su`, `passwd`, AUR helpers, and the shell aliases that hide `sudo`), because failed attempts lock the account.
#   Asked, every time: dependency changes, publishing, and commands that delete files or discard work.
set -u
. "$(dirname "$0")/common.sh"
trap deny_unless_decided EXIT

[ -n "$(field '.toolCall.name')" ] || decide deny "The shell guard got input it cannot read, so it denied the call. Tell the user."
command=$(field '[.toolCall.args.CommandLine, .toolCall.args.Input] | map(strings) | join("\n")')
[ -n "$command" ] || decide allow
matches() { printf '%s' "$command" | grep -Eq "$1"; }

# An env or credential file path anywhere in the command blocks, including inside quotes, after `--flag=`, and in inline code.
# Example env files hold no secrets; reading them is fine, copying one to a real env file is the user's job.
# A name is a path only when nothing before it makes it part of a longer word (`process.env`), a glob (`*.env`) or a regex (`\.env`).
path_start='(^|[^[:alnum:]_.*\\-])'
without_examples=$(printf '%s' "$command" | sed -E 's#\.env\.(example|sample|template)($|[^[:alnum:]_.-])#\2#g')
if printf '%s' "$without_examples" | grep -Eq "$path_start"'\.env($|[^[:alnum:]_-])'; then
  decide deny "Env files hold secrets and stay out of the session. Read .env.example for variable names, or ask the user."
fi
if matches "$path_start"'(\.(npmrc|netrc|envrc|git-credentials|config/gh/hosts\.yml|docker/config\.json|kube/config)($|[^[:alnum:]_.-])|\.(ssh|aws)/)' ||
  matches '(\.(pem|p12)|id_(rsa|ed25519)[[:alnum:]_.-]*)($|[^[:alnum:]_.-])'; then
  decide deny "Credential files hold tokens and stay out of the session. Ask the user."
fi

git_command='(^|[^[:alnum:]_.-])git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|--?[[:alnum:]-]+(=[^[:space:]]+)?))*[[:space:]]+'
word_end='($|[^[:alnum:]_-])'
if matches "$git_command"'(add|stage|rm|mv|commit|commit-tree|push|stash|merge|pull|revert|cherry-pick|am|update-index)'"$word_end" ||
  matches '(^|[^[:alnum:]_.-])gh[[:space:]]+pr[[:space:]]+merge'"$word_end"; then
  decide deny "Staging, stashing, committing, merging, pulling, and pushing are the user's. Reply with the commit message and stop."
fi

if matches '(^|[^[:alnum:]_./-]|bin/)(sudo|sudoedit|pkexec|su|doas|run0|passwd|chsh|paru|yay|pacdel|packill|pacwipe|pacupdate)($|[^[:alnum:]_.-])'; then
  decide deny "Commands that ask for the user's password are the user's. Reply with the exact command for the user to run and stop."
fi

protected='(package-lock\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?|Cargo\.lock|go\.sum|uv\.lock|poetry\.lock|(^|[[:space:]"'"'"'/])migrations?/|(^|[[:space:]"'"'"'/])\.git(/|[[:space:]"'"'"']|$)|\.(gemini/config|agents)/hooks\.json|\.gemini/antigravity-cli/settings\.json)'
writes='(^|[^[:alnum:]_-])(rm|mv|cp|tee|truncate|dd|touch|ln|rsync|unlink|patch|chmod|chown)[[:space:]]|sed[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-(-in-place|[[:alnum:]]*i)|perl[[:space:]]+-[[:alnum:]]*i|(node|deno|bun|python[0-9.]*|ruby|perl)[[:space:]]+(--eval|--print|-[[:alnum:]]*[ecp])([[:space:]]|$)|[^0-9&=-]>'
# A redirect to /dev/null writes nothing, so it must not turn a read of a protected path into a block.
if matches "$protected" && printf '%s' "$command" | sed -E 's#>[[:space:]]*/dev/null##g' | grep -Eq "$writes"; then
  decide deny "Lockfiles, migrations, .git internals and Antigravity's hooks.json and settings.json change only through their own tool or by the user. Say what must change and stop."
fi

if matches '(^|[^[:alnum:]_./-])(npm[[:space:]]+(install|i|uninstall|publish)|(pnpm|yarn)[[:space:]]+(add|install|remove|publish)|vp[[:space:]]+(install|i|add|remove|rm|un|uninstall|update|up|publish)|pip[0-9.]*[[:space:]]+install|uv[[:space:]]+add|cargo[[:space:]]+(add|remove|install|update|publish)|go[[:space:]]+get)'"$word_end"; then
  decide force_ask "This changes dependencies or publishes. Approve only if the plan names it."
fi
if matches '(^|[^[:alnum:]_.-])rm([[:space:]]+-[^[:space:]]+)*[[:space:]]+(-[[:alnum:]]*[rR][[:alnum:]]*|--recursive)'"$word_end" ||
  matches '(^|[^[:alnum:]_.-])find[[:space:]].*[[:space:]]-delete($|[^[:alnum:]_-])'; then
  decide force_ask "This deletes files."
fi
if matches "$git_command"'(reset|clean|restore|rebase|branch[[:space:]]+-D|tag[[:space:]]+-d|checkout[[:space:]]+([^-][^[:space:]]*[[:space:]]+)?(--|\.))($|[^[:alnum:]_./-])'; then
  decide force_ask "This discards or rewrites work."
fi

decide allow
