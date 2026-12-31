#!/usr/bin/env bash
# PreToolUse hook (run_command, manage_task). Read-only architect mode:
#
#   Denied:
#   - Any use of a real env file or credential file (npmrc, netrc, envrc, git/gh credentials, pypirc, pgpass, my.cnf,
#     docker/kube configs, ~/.ssh, ~/.aws, pem/key/p12/pfx/jks/keystore files, SSH keys, service-account JSON).
#   - Git mutations (add, stage, rm, mv, commit, push, stash, merge, pull, revert, cherry-pick, am, apply, update-index,
#     reset, clean, restore, rebase, checkout, switch, branch -d/-D/-m/-M/-c/-C, tag -d/-a) and `gh pr merge`.
#   - Privilege escalation (`sudo`, `sudoedit`, `pkexec`, `su`, `doas`, `run0`, `passwd`, `chsh`) and AUR helpers (`paru`, `yay`).
#   - Dependency installs/publishing, `find -delete`, nested shell wrappers (`sh -c`, `bash -c`, `eval`),
#     `xargs`/`-exec` write commands, inline script evals, and any shell command or redirection that writes files.
set -u
. "$(dirname "$0")/common.sh"
trap deny_unless_decided EXIT

tool_name=""
command=""
if command -v jq >/dev/null 2>&1; then
  {
    IFS= read -r -d '' tool_name || true
    IFS= read -r -d '' command || true
  } < <(jq -j '[
    (.toolCall.name // ""),
    ([.toolCall.args.CommandLine, .toolCall.args.Input] | map(strings) | join("\n"))
  ] | map(tostring + "\u0000") | add' <<<"$input" 2>/dev/null || true)
fi
[ -n "$tool_name" ] || decide deny "The shell guard got input it cannot read, so it denied the call. Tell the user."
[ -n "$command" ] || decide allow
matches() { printf '%s' "$command" | grep -Eq "$1"; }

# An env or credential file path anywhere in the command denies, including inside quotes, after `--flag=`, and in inline code.
# Example env files hold no secrets; a name is a path only when nothing before it makes it part of a longer word (`process.env`).
path_start='(^|[^[:alnum:]_.*\\-])'
without_examples=$(printf '%s' "$command" | sed -E 's#\.env\.(example|sample|template)($|[^[:alnum:]_.-])#\2#g')
if printf '%s' "$without_examples" | grep -Eq "$path_start"'\.env($|[^[:alnum:]_-])'; then
  decide deny "Env files hold secrets and stay out of the session. Read .env.example for variable names, or ask the user."
fi
if matches "$path_start"'(\.(npmrc|netrc|envrc(\.[^[:space:]"'"'"';|&]*)?|git-credentials|pypirc|pgpass|my\.cnf|config/gh/hosts\.yml|docker/config\.json|kube/config)($|[^[:alnum:]_.-])|\.(ssh|aws)(/|$|[^[:alnum:]_.-]))' ||
  matches '(\.(pem|key|p12|pfx|jks|keystore)|id_(rsa|ed25519|ecdsa|dsa)[[:alnum:]_.-]*|service-account[^[:space:]"'"'"';|&]*\.json)($|[^[:alnum:]_.-])'; then
  decide deny "Credential files hold tokens and stay out of the session. Ask the user."
fi

git_command='(^|[^[:alnum:]_.-])git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|--?[[:alnum:]-]+(=[^[:space:]]+)?))*[[:space:]]+'
word_end='($|[^[:alnum:]_-])'
if matches "$git_command"'(add|stage|rm|mv|commit|commit-tree|push|stash|merge|pull|revert|cherry-pick|am|apply|update-index|reset|clean|restore|rebase|checkout|switch|branch[[:space:]]+-[dDmMcC]|tag[[:space:]]+-[da])'"$word_end" ||
  matches '(^|[^[:alnum:]_.-])gh[[:space:]]+pr[[:space:]]+merge'"$word_end"; then
  decide deny "Antigravity is read-only. Git mutations and merges are the user's."
fi

if matches '(^|[^[:alnum:]_./-]|/)(sudo|sudoedit|pkexec|su|doas|run0|passwd|chsh|paru|yay)($|[^[:alnum:]_.-])'; then
  decide deny "Commands that raise privileges or manage system packages are the user's."
fi

if matches '(^|[^[:alnum:]_./-])(npm[[:space:]]+(install|i|uninstall|publish)|(pnpm|yarn)[[:space:]]+(add|install|remove|publish)|bun[[:space:]]+(add|install|i|remove|rm|update|publish)|vp[[:space:]]+(install|i|add|remove|rm|un|uninstall|update|up|publish)|pip[0-9.]*[[:space:]]+install|uv[[:space:]]+(add|remove|sync|publish)|poetry[[:space:]]+(add|remove|install|update|publish)|cargo[[:space:]]+(add|remove|install|update|publish)|go[[:space:]]+get)'"$word_end" ||
  matches '(^|[^[:alnum:]_.-])find[[:space:]].*[[:space:]]-delete($|[^[:alnum:]_-])'; then
  decide deny "Antigravity is read-only. Dependency changes and deletions are not allowed."
fi

# Quoted text is a search pattern or format, not a write; redirecting to /dev/null or another fd writes nothing.
# Nested shell wrappers (`sh -c`, `bash -c`, `eval`) and `xargs`/`-exec` write commands are denied so quotes cannot hide writes.
cmd_pos='(^|[;&|(`])[[:space:]]*(/[^[:space:]]*/)?'
write_bins='(rm|mv|cp|tee|truncate|dd|touch|ln|rsync|unlink|patch|chmod|chown|mkdir|rmdir)'
writes="${cmd_pos}(${write_bins}|eval)([[:space:]]|$)"
writes="${writes}|${cmd_pos}(sh|bash|zsh|dash|ksh|fish)[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-[[:alnum:]]*c([[:space:]]|$)"
writes="${writes}|${cmd_pos}(sed[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-(-in-place|[[:alnum:]]*i)|perl[[:space:]]+-[[:alnum:]]*i|(node|deno|bun|python[0-9.]*|ruby|perl)[[:space:]]+(--eval|--print|-[[:alnum:]]*[ecp])([[:space:]]|$))"
writes="${writes}|[[:space:]](xargs|-exec)[[:space:]](.*[[:space:]]|.*/)?(${write_bins}|sh|bash|zsh|dash|ksh|fish)([[:space:]]|$)"
writes="${writes}|(^|[^=-])>([^&]|$)"
if printf '%s' "$command" | sed -E "s#'[^']*'##g; s#\"[^\"]*\"##g; s#>[[:space:]]*/dev/null##g" | grep -Eq "$writes"; then
  decide deny "Antigravity is configured for read-only architectural review. Use a read-only command."
fi

decide allow
