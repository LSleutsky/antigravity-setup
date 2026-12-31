#!/usr/bin/env bash
# Installs this repo into a throwaway HOME and checks the merges, legacy cleanup, what other tools added,
# and both read-only guards against input in the format Antigravity documents. Touches nothing outside that HOME.
# Antigravity itself is not run; README.md, under Verify, lists the live checks.
set -u

repo_dir=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d "$HOME/.antigravity-setup-verify.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
export TMPDIR="$scratch/tmp"
gemini="$HOME/.gemini"
config="$gemini/config"
setup="$gemini/setup"
cli_settings="$gemini/antigravity-cli/settings.json"
mkdir -p "$config/skills/ac" "$config/agents" "$config/rules" "$setup/context" "$gemini/antigravity-cli" "$HOME/.agents/skills/linked" "$TMPDIR"
failures=0

check() {
  if [ "$2" = "$3" ]; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s: expected %s, got %s\n' "$1" "$3" "$2"
    failures=$((failures + 1))
  fi
}
count() { wc -l | tr -d ' '; }

# 1. Install over Omarchy shared links, third-party hooks, and legacy builder manifest entries.
printf 'shared rules\n' >"$HOME/.agents/AGENTS.md"
ln -s "$HOME/.agents/AGENTS.md" "$gemini/AGENTS.md"
printf 'linked\n' >"$HOME/.agents/skills/linked/SKILL.md"
ln -s "$HOME/.agents/skills/linked" "$config/skills/linked"
printf '{"herdr":{"PreInvocation":[{"type":"command","command":"other-tool"}]},"setup":{"SessionStart":[{"type":"command","command":"%s/hooks/session-context.sh"}],"Stop":[{"type":"command","command":"%s/hooks/stop-check.sh"}]}}\n' "$setup" "$setup" >"$config/hooks.json"
printf '{"colorScheme":"dark","permissions":{"allow":["command(ls)","read_file(%s/.gemini/config/rules)","write_file(%s/.gemini/setup/context)","write_file(%s/.gemini/setup/worklogs)","write_file(%s/.gemini/setup/docs)"],"ask":["command(curl)"]}}\n' "$HOME" "$HOME" "$HOME" "$HOME" >"$cli_settings"
printf '{"allow":["read_file(%s/.gemini/config/rules)","write_file(%s/.gemini/setup/context)","write_file(%s/.gemini/setup/worklogs)","write_file(%s/.gemini/setup/docs)"],"deny":[]}\n' "$HOME" "$HOME" "$HOME" "$HOME" >"$setup/settings.json"
printf 'skills/ac\nagents/reviewer.md\nrules/typescript.md\n' >"$setup/manifest"
printf 'old\n' >"$config/skills/ac/SKILL.md"
printf 'old\n' >"$config/agents/reviewer.md"
printf 'old\n' >"$config/rules/typescript.md"
printf 'custom\n' >"$config/rules/custom-user.md"
printf 'state\n' >"$setup/context/kept.md"

(cd / && bash "$repo_dir/install.sh") >"$scratch/install1.log" 2>&1
check "install from / exits 0" "$?" "0"
cp "$cli_settings" "$scratch/settings1.json"
cp "$config/hooks.json" "$scratch/hooks1.json"
(cd "$HOME" && bash "$repo_dir/install.sh") >"$scratch/install2.log" 2>&1
check "reinstall from home exits 0" "$?" "0"
check "reinstall leaves settings.json identical" "$(cmp -s "$scratch/settings1.json" "$cli_settings" && echo same)" "same"
check "reinstall leaves hooks.json identical" "$(cmp -s "$scratch/hooks1.json" "$config/hooks.json" && echo same)" "same"
check "reinstall keeps existing user files in setup" "$(cat "$setup/context/kept.md")" "state"
check "settings keep user rules and drop legacy write allow" "$(jq -r '.colorScheme + .permissions.allow[0] + .permissions.ask[0]' "$cli_settings")" "darkcommand(ls)command(curl)"
check "settings have no legacy write_file allow rules" "$(jq '[.permissions.allow[] | select(startswith("write_file("))] | length' "$cli_settings")" "0"
check "settings dropped legacy config/rules allow rule" "$(jq '[.permissions.allow[] | select(endswith("/config/rules)"))] | length' "$cli_settings")" "0"
check "settings deny all write_file calls" "$(jq '[.permissions.deny[] | select(. == "write_file(*)")] | length' "$cli_settings")" "1"
check "settings hold every deny rule" "$(jq '.permissions.deny | length' "$cli_settings")" "$(jq '.permissions.deny | length' "$repo_dir/settings.json")"
check "permission paths are absolute" "$(grep -c '(~' "$cli_settings")" "0"
check "another tool's hook is kept" "$(jq -r '.herdr.PreInvocation[0].command' "$config/hooks.json")" "other-tool"
check "legacy setup hook events are wiped on upgrade" "$(jq -r '.setup | keys | join(",")' "$config/hooks.json")" "PreToolUse"
check "every hook script exists and runs" "$(jq -r '.setup | .. | .command? // empty' "$config/hooks.json" | while read -r c; do [ -x "$c" ] || echo "$c"; done | count)" "0"
check "only two guard hooks are registered" "$(jq '[.setup | .. | .command? // empty] | length' "$config/hooks.json")" "2"
check "AGENTS.md is this repo's" "$([ ! -L "$gemini/AGENTS.md" ] && cmp -s "$repo_dir/AGENTS.md" "$gemini/AGENTS.md" && echo yes)" "yes"
check "shared AGENTS.md is untouched" "$(cat "$HOME/.agents/AGENTS.md")" "shared rules"
check "linked skill is still a link that resolves" "$([ -L "$config/skills/linked" ] && cat "$config/skills/linked/SKILL.md")" "linked"
check "legacy builder skill removed" "$([ -e "$config/skills/ac" ] && echo there || echo gone)" "gone"
check "legacy builder agent removed" "$([ -e "$config/agents/reviewer.md" ] && echo there || echo gone)" "gone"
check "empty legacy agents dir removed" "$([ -e "$config/agents" ] && echo there || echo gone)" "gone"
check "legacy auto-loaded rule removed" "$([ -e "$config/rules/typescript.md" ] && echo there || echo gone)" "gone"
check "non-repo user rule preserved" "$(cat "$config/rules/custom-user.md")" "custom"
check "skills installed" "$(for item in "$repo_dir/skills"/*; do diff -rq "$item" "$config/skills/$(basename "$item")"; done | count)" "0"
check "exactly three manual skills shipped" "$(find "$repo_dir/skills" -mindepth 1 -maxdepth 1 -type d | count)" "3"
check "every skill is manual only" "$(grep -L '^disable-model-invocation: true$' "$repo_dir"/skills/*/SKILL.md | count)" "0"
check "on-demand rules installed under setup" "$(diff -rq "$repo_dir/rules" "$setup/rules" | count)" "0"
check "on-demand stacks installed under setup" "$(diff -rq "$repo_dir/stacks" "$setup/stacks" | count)" "0"
check "on-demand rules have no auto-trigger frontmatter" "$(grep -l '^trigger:' "$repo_dir"/rules/*.md | count)" "0"
check "nothing installed points at Claude Code or Codex internals" "$(grep -rlE '\.claude/|\.codex/|CLAUDE_' "$gemini/AGENTS.md" "$config/skills" "$setup/hooks" "$setup/rules" "$setup/stacks" | count)" "0"

PATH="/tmp/fakebin:/opt/app/.venv/bin:/opt/app/node_modules/.bin:$PATH" bash "$repo_dir/install.sh" >/dev/null 2>&1
check "saved PATH strips transient dirs" "$(grep -Ec '(^|:)(/tmp/fakebin|/opt/app/\.venv/bin|/opt/app/node_modules/\.bin)(:|$)' "$setup/path")" "0"

echo 'skills/gone' >>"$setup/manifest"
mkdir "$config/skills/gone"
bash "$repo_dir/install.sh" >/dev/null 2>&1
check "a skill deleted here is deleted there" "$([ -e "$config/skills/gone" ] && echo there || echo gone)" "gone"

echo '{ broken' >"$cli_settings"
bash "$repo_dir/install.sh" >/dev/null 2>&1
check "install stops on a settings.json it cannot merge" "$?$(cat "$cli_settings")" "1{ broken"
cp "$scratch/settings1.json" "$cli_settings"

# 2. The guards, run the way Antigravity runs them: through sh, from the folder that holds hooks.json.
repo="$scratch/app"
mkdir -p "$repo/src" "$repo/db/migrations"
git -C "$repo" init -q
hooks="$setup/hooks"
event() { jq -cn --arg cwd "$repo" --argjson extra "$1" '{conversationId: "v", rootConversationId: "v", workspacePaths: [$cwd], cwd: $cwd, modelName: "m", lastUserInput: "go", artifactDirectoryPath: "/artifacts/v"} + $extra'; }
run() { (cd "$config" && sh -c "$hooks/$1"); }
shell_guard() { event "$(jq -cn --arg c "$1" '{toolCall: {id: "t", name: "run_command", args: {CommandLine: $c}}, stepIdx: 1}')" | run bash-guard.sh | jq -r .decision; }
while IFS='|' read -r expected command; do
  check "bash-guard: $command" "$(shell_guard "$command")" "$expected"
done <<'CASES'
deny|git add .
deny|git commit -m x
deny|git push origin main
deny|git -C . commit -m x
deny|git -c user.name=x commit
deny|bash -c "git push"
deny|bash -c "rm -rf src"
deny|sh -c 'echo x > a.ts'
deny|eval "touch a.ts"
deny|cd src && git stash
deny|git pull
deny|git merge main
deny|git checkout -b topic
deny|git checkout -- a.ts
deny|git checkout main -- a.ts
deny|git checkout .
deny|git switch main
deny|git apply patch.diff
deny|git reset --hard
deny|git branch -D old
deny|git branch -d old
deny|git tag -a v1 -m v1
deny|gh pr merge 1
deny|cat .env
deny|cat apps/web/.env.local
deny|ls ~/.ssh
deny|cat ~/.ssh/id_ed25519
deny|cat ~/.npmrc
deny|cat ~/.pypirc
deny|cat ~/.pgpass
deny|cat ~/.my.cnf
deny|cat tls.key
deny|cat service-account-prod.json
deny|cp .env.example .env
deny|sudo ls
deny|bash -c "/usr/bin/sudo ls"
deny|paru -Syu
deny|npm install react
deny|pnpm add zod
deny|bun add zod
deny|uv sync
deny|poetry add httpx
deny|cargo add serde
deny|find . -name x -delete
deny|find . -name '*.ts' -exec rm {} +
deny|ls | xargs rm
deny|ls | xargs -0 /bin/rm
deny|rm a.txt
deny|/bin/rm a.ts
deny|rm -rf dist
deny|mv a.ts b.ts
deny|cp a.ts b.ts
deny|touch a.ts
deny|mkdir newdir
deny|sed -i 's/a/b/' a.ts
deny|python3 -c 'print(1)'
deny|node -e 'console.log(1)'
deny|echo x > a.ts
deny|> a.ts
deny|echo x >> a.ts
deny|cat a.ts 2> err.log
deny|cat a.ts &> out.log
deny|echo {} > ~/.gemini/config/hooks.json
allow|git status --short
allow|git diff HEAD
allow|git merge-base main HEAD
allow|git branch --show-current
allow|git log --oneline -5
allow|git log --since=6.months --format= --name-only
allow|git show HEAD:package.json
allow|cat .env.example
allow|grep -r process.env src
allow|rg patch src/a.ts
allow|grep ln src/a.ts
allow|cat src/rm
allow|ls | xargs grep foo
allow|grep "a > b" src/a.ts
allow|grep foo src/a.ts > /dev/null
allow|grep foo src/a.ts >/dev/null 2>&1
allow|cat package-lock.json 2>/dev/null
allow|echo note >&2
allow|rg "foo => bar" src
allow|npm run lint
allow|npm test
CASES

check "bash-guard: text typed into a running command" "$(event '{"toolCall":{"name":"manage_task","args":{"Action":"send_input","TaskId":"1","Input":"git push\n"}}}' | run bash-guard.sh | jq -r .decision)" "deny"
check "bash-guard: a task call with no text" "$(event '{"toolCall":{"name":"manage_task","args":{"Action":"status","TaskId":"1"}}}' | run bash-guard.sh | jq -r .decision)" "allow"
for guard in bash-guard.sh file-guard.sh; do
  check "$guard: unreadable input is denied" "$(printf 'not json' | run "$guard" | jq -r .decision)" "deny"
  check "$guard: exits 0 when it denies" "$(printf 'not json' | run "$guard" >/dev/null 2>&1; echo $?)" "0"
done

# A PATH with everything the guards need except jq.
mkdir "$scratch/nojq"
for tool in bash sh cat dirname basename grep sed git; do ln -s "$(command -v "$tool")" "$scratch/nojq/$tool"; done
mv "$setup/path" "$scratch/path"
check "bash-guard: denies without jq" "$(event '{"toolCall":{"name":"run_command","args":{"CommandLine":"ls"}}}' | PATH="$scratch/nojq" "$hooks/bash-guard.sh" 2>/dev/null | jq -r .decision)" "deny"
mv "$scratch/path" "$setup/path"
check "bash-guard: finds jq through the recorded PATH" "$(event '{"toolCall":{"name":"run_command","args":{"CommandLine":"ls"}}}' | env -i PATH="$scratch/nojq" "$hooks/bash-guard.sh" | jq -r .decision)" "allow"

file_guard() { event "$(jq -cn --arg t "$1" --arg p "$2" '{toolCall: {id: "t", name: $t, args: {Path: $p}}, stepIdx: 1}')" | run file-guard.sh | jq -r .decision; }
while IFS='|' read -r expected tool path; do
  check "file-guard: $tool $path" "$(file_guard "$tool" "$path")" "$expected"
done <<CASES
deny|read_file|$repo/.env
deny|read_file|$repo/apps/web/.env.local
deny|read_file|.env
deny|read_file|src/../.env
deny|read_file|$HOME/.ssh
deny|read_file|$HOME/.ssh/config
deny|read_file|~/.aws/credentials
deny|read_file|$HOME/.pypirc
deny|read_file|$HOME/.pgpass
deny|read_file|$HOME/.my.cnf
deny|read_file|$repo/server.pem
deny|read_file|$repo/tls.key
deny|read_file|$repo/service-account.json
allow|read_file|$repo/.env.example
allow|read_file|$repo/package-lock.json
allow|read_file|$repo/src/a.ts
allow|read_file|/obsidian/Tickets/ABC-123/ABC-123 Spec.md
allow|read_file|$setup/rules/typescript.md
allow|read_file|$setup/stacks/nextjs.md
deny|write_file|$repo/.env
deny|write_file|$repo/src/a.ts
deny|edit_file|src/a.ts
deny|edit_file|$repo/package-lock.json
deny|write_file|$repo/.git/hooks/pre-commit
deny|edit_file|$config/hooks.json
deny|edit_file|$cli_settings
deny|write_file|$repo/db/migrations/1.sql
deny|edit_file|$hooks/bash-guard.sh
deny|edit_file|$gemini/AGENTS.md
deny|write_file|/obsidian/Tickets/ABC-123/ABC-123 Spec.md
deny|write_file|/artifacts/v/plan.md
deny|write_file|$setup/context/app.md
CASES

# 3. Both guards answer with JSON even outside any repo.
for dir in "$HOME" / /tmp ""; do
  check "bash-guard runs in '$dir'" "$(jq -cn --arg cwd "$dir" '{conversationId: "w", cwd: $cwd, workspacePaths: [], toolCall: {id: "t", name: "run_command", args: {CommandLine: "ls"}}}' | run bash-guard.sh 2>&1 | jq -r .decision)" "allow"
  check "file-guard runs in '$dir'" "$(jq -cn --arg cwd "$dir" '{conversationId: "w", cwd: $cwd, workspacePaths: [], toolCall: {id: "t", name: "read_file", args: {Path: "/etc/hosts"}}}' | run file-guard.sh 2>&1 | jq -r .decision)" "allow"
done

printf '\n%s failed\n' "$failures"
[ "$failures" -eq 0 ]
