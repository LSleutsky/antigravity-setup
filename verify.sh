#!/usr/bin/env bash
# Installs this repo into a throwaway HOME and checks the merges, what other tools added, and each hook against input in the
# format Antigravity documents. Touches nothing outside that HOME. Antigravity itself is not run; README.md, under Verify, lists the live checks.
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
mkdir -p "$config/skills" "$gemini/antigravity-cli" "$HOME/.agents/skills/linked" "$TMPDIR"
failures=0

check() {
  if [ "$2" = "$3" ]; then
    printf 'PASS  %s\n' "$1"
  else
    printf 'FAIL  %s: expected %s, got %s\n' "$1" "$3" "$2"
    failures=$((failures + 1))
  fi
}
has() { grep -qF -- "$2" "$1" && echo yes || echo no; }
count() { wc -l | tr -d ' '; }

# 1. Install over what Omarchy and other tools leave: a shared AGENTS.md link, a linked skill, a hook and settings of their own.
printf 'shared rules\n' >"$HOME/.agents/AGENTS.md"
ln -s "$HOME/.agents/AGENTS.md" "$gemini/AGENTS.md"
printf 'linked\n' >"$HOME/.agents/skills/linked/SKILL.md"
ln -s "$HOME/.agents/skills/linked" "$config/skills/linked"
printf '{"herdr":{"PreInvocation":[{"type":"command","command":"other-tool"}]}}\n' >"$config/hooks.json"
printf '{"colorScheme":"dark","permissions":{"allow":["command(ls)"],"ask":["command(curl)"]}}\n' >"$cli_settings"
(cd / && bash "$repo_dir/install.sh") >"$scratch/install1.log" 2>&1
check "install from / exits 0" "$?" "0"
cp "$cli_settings" "$scratch/settings1.json"
cp "$config/hooks.json" "$scratch/hooks1.json"
echo 'state' >"$setup/context/kept.md"
(cd "$HOME" && bash "$repo_dir/install.sh") >"$scratch/install2.log" 2>&1
check "reinstall from home exits 0" "$?" "0"
check "reinstall leaves settings.json identical" "$(cmp -s "$scratch/settings1.json" "$cli_settings" && echo same)" "same"
check "reinstall leaves hooks.json identical" "$(cmp -s "$scratch/hooks1.json" "$config/hooks.json" && echo same)" "same"
check "reinstall keeps the context files" "$(cat "$setup/context/kept.md")" "state"
check "settings keep what was there" "$(jq -r '.colorScheme + .permissions.allow[0] + .permissions.ask[0]' "$cli_settings")" "darkcommand(ls)command(curl)"
check "settings hold every deny rule" "$(jq '.permissions.deny | length' "$cli_settings")" "$(jq '.permissions.deny | length' "$repo_dir/settings.json")"
check "permission paths are absolute" "$(grep -c '(~' "$cli_settings")" "0"
check "another tool's hook is kept" "$(jq -r '.herdr.PreInvocation[0].command' "$config/hooks.json")" "other-tool"
check "every hook script exists and runs" "$(jq -r '.setup | .. | .command? // empty' "$config/hooks.json" | while read -r c; do [ -x "$c" ] || echo "$c"; done | count)" "0"
check "hooks are registered" "$(jq '[.setup | .. | .command? // empty] | length' "$config/hooks.json")" "6"
check "AGENTS.md is this repo's" "$([ ! -L "$gemini/AGENTS.md" ] && cmp -s "$repo_dir/AGENTS.md" "$gemini/AGENTS.md" && echo yes)" "yes"
check "shared AGENTS.md is untouched" "$(cat "$HOME/.agents/AGENTS.md")" "shared rules"
check "linked skill is still a link that resolves" "$([ -L "$config/skills/linked" ] && cat "$config/skills/linked/SKILL.md")" "linked"
for owned in skills agents rules; do
  check "$owned installed" "$(for item in "$repo_dir/$owned"/*; do diff -rq "$item" "$config/$owned/$(basename "$item")"; done | count)" "0"
done
check "every skill is manual only" "$(grep -L '^disable-model-invocation: true$' "$repo_dir"/skills/*/SKILL.md | count)" "0"
check "every rule has a valid trigger" "$(grep -LE '^trigger: (glob|model_decision)$' "$repo_dir"/rules/*.md | count)" "0"
check "every rule has a description" "$(grep -L '^description:' "$repo_dir"/rules/*.md | count)" "0"
check "nothing installed points at Claude Code or Codex" "$(grep -rlE '\.claude/|\.codex/|CLAUDE_' "$gemini/AGENTS.md" "$config/agents" "$config/skills" "$config/rules" "$setup/hooks" | count)" "0"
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
printf '{"dependencies":{"next":"16.0.0"}}\n' >"$repo/package.json"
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
deny|cd src && git stash
deny|git pull
deny|git merge main
deny|gh pr merge 1
deny|cat .env
deny|cat apps/web/.env.local
deny|cat ~/.ssh/id_ed25519
deny|cat ~/.npmrc
deny|cat service-account-prod.json
deny|cp .env.example .env
deny|sudo ls
deny|bash -c "/usr/bin/sudo ls"
deny|paru -Syu
deny|echo x > package-lock.json
deny|echo x > migrations/001.sql
deny|rm .git/index.lock
deny|echo {} > ~/.gemini/config/hooks.json
deny|echo {} > ~/.gemini/config/mcp_config.json
force_ask|npm install react
force_ask|pnpm add zod
force_ask|bun add zod
force_ask|uv sync
force_ask|poetry add httpx
force_ask|cargo add serde
force_ask|rm -rf dist
force_ask|rm -f -r dist
force_ask|find . -name x -delete
force_ask|git reset --hard
force_ask|git checkout -- a.ts
force_ask|git checkout main -- a.ts
force_ask|git checkout .
force_ask|git branch -D old
allow|git status --short
allow|git diff HEAD
allow|git merge-base main HEAD
allow|git checkout -b topic
allow|git log --oneline -5
allow|cat .env.example
allow|grep -r process.env src
allow|grep foo migrations/001.sql > /tmp/out
allow|npm run lint
allow|npm test
allow|rm a.txt
allow|cat package-lock.json 2>/dev/null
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
deny|read_file|$HOME/.ssh/config
deny|read_file|~/.aws/credentials
deny|read_file|$repo/server.pem
deny|read_file|$repo/service-account.json
allow|read_file|$repo/.env.example
allow|read_file|$repo/package-lock.json
allow|read_file|/etc/hosts
deny|write_file|$repo/.env
deny|edit_file|$repo/package-lock.json
deny|write_file|$repo/.git/hooks/pre-commit
deny|edit_file|$config/hooks.json
deny|edit_file|$config/mcp_config.json
deny|edit_file|$cli_settings
deny|write_file|$repo/.agents/hooks.json
deny|write_file|$repo/.agent/hooks.json
force_ask|write_file|$repo/db/migrations/1.sql
force_ask|edit_file|$hooks/bash-guard.sh
force_ask|edit_file|$gemini/AGENTS.md
ask|write_file|/outside/a.ts
allow|write_file|$repo/src/a.ts
allow|edit_file|src/a.ts
allow|write_file|/artifacts/v/plan.md
allow|write_file|$setup/context/app.md
CASES

# 3. A session: context at start, then turns with an over-budget edit, a forbidden cast, and a shell edit.
printf 'app context line\n' >"$setup/context/app.md"
event '{}' | run session-context.sh >"$scratch/start.json"
jq -r '.injectSteps[0].systemMessage.systemMessage' "$scratch/start.json" >"$scratch/start.txt"
check "session-context injects the context file" "$(has "$scratch/start.txt" 'app context line')" "yes"
check "session-context injects the framework rules" "$(has "$scratch/start.txt" "$(head -n 1 "$repo_dir/stacks/nextjs.md")")" "yes"

git -C "$repo" add -A
git -C "$repo" -c user.name=v -c user.email=v@v -c commit.gpgsign=false commit -qm init
turn_start() { event "$(jq -cn --arg p "$1" '{invocationNum: 0, lastUserInput: $p}')" | run turn-start.sh; }
stop_with() { event "$1" | run stop-check.sh; }
stop() { stop_with '{"terminationReason":"NO_TOOL_CALL"}'; }
edited() { event "$(jq -cn --arg p "$1" '{toolCall: {id: "t", name: "write_file", args: {Path: $p}}, result: "ok"}')" | run record-edit.sh; }
check "turn-start prints an empty object" "$(turn_start one)" "{}"
seq 1 200 | sed 's/^/export const v/; s/$/ = 1/' >"$repo/src/big.ts"
check "record-edit prints an empty object" "$(edited "file://$repo/src/big.ts")" "{}"
turn_start one >/dev/null
stop >"$scratch/stop.json"
check "stop-check holds an over-budget turn" "$(jq -r .decision "$scratch/stop.json")" "continue"
check "stop-check names the budget" "$(jq -r .reason "$scratch/stop.json" | grep -c 'The budget is 150 added lines')" "1"
turn_start one >/dev/null
check "stop-check lets the justified turn end" "$(stop | jq -r .decision)" "stop"
check "a finished turn leaves no temp files" "$(ls "$TMPDIR" | count)" "0"

# Test files do not trip the non-test bloat budget.
turn_start testbudget >/dev/null
seq 1 200 | sed 's/^/export const t/; s/$/ = 1/' >"$repo/src/big.test.ts"
check "stop-check excludes test files from bloat budget" "$(stop | jq -r .decision)" "stop"
rm -f "$repo/src/big.test.ts"

# Net-negative refactors do not trip line_budget.
seq 1 220 | sed 's/^/export const old/; s/$/ = 1/' >"$repo/src/shrink.ts"
git -C "$repo" add src/shrink.ts
git -C "$repo" -c user.name=v -c user.email=v@v -c commit.gpgsign=false commit -qm shrink-base
turn_start shrink >/dev/null
seq 1 160 | sed 's/^/export const clean/; s/$/ = 1/' >"$repo/src/shrink.ts"
check "stop-check allows net-negative refactor over 150 added lines" "$(stop | jq -r .decision)" "stop"
git -C "$repo" checkout -- src/shrink.ts

# Multi-turn slop isolation + tightened regexes (no false positives on Fixed/assertive; catches em-dash & narrating comment).
turn_start two >/dev/null
printf 'const user = input as unknown as User;\n' >"$repo/src/cast.ts"
stop >"$scratch/stop.json"
check "stop-check holds a double cast written by the shell" "$(jq -r .reason "$scratch/stop.json" | grep -c 'src/cast.ts: const user = input as unknown as User')" "1"
check "stop-check leaves the last turn's file alone" "$(jq -r .reason "$scratch/stop.json" | grep -c 'big.ts')" "0"
# Finish turn two, then edit cast.ts again in turn two-b (as tracked file) without re-flagging prior turn's cast.
check "stop-check ends turn two" "$(stop | jq -r .decision)" "stop"
printf 'export const keep = 1;\n' >"$repo/src/tracked.ts"
git -C "$repo" add src/tracked.ts
git -C "$repo" -c user.name=v -c user.email=v@v -c commit.gpgsign=false commit -qm tracked
turn_start tracked1 >/dev/null
printf 'export const x = input as unknown as User;\n' >>"$repo/src/tracked.ts"
check "turn 1 catches cast in tracked file" "$(stop | jq -r .decision)" "continue"
check "turn 1 finishes after second stop" "$(stop | jq -r .decision)" "stop"
git -C "$repo" config diff.mnemonicPrefix true
git -C "$repo" config diff.noprefix true
turn_start tracked2 >/dev/null
printf '// Fixed header height\nexport const label = "\303\227";\n' >>"$repo/src/tracked.ts"
check "turn 2 ignores prior turn cast and valid UI copy/comment" "$(stop | jq -r .decision)" "stop"
git -C "$repo" config --unset diff.mnemonicPrefix
git -C "$repo" config --unset diff.noprefix
turn_start tracked3 >/dev/null
printf '// Fixed the race condition\n' >>"$repo/src/tracked.ts"
check "stop-check catches narrating comment" "$(stop | jq -r .decision)" "continue"
check "turn 3 ends cleanly" "$(stop | jq -r .decision)" "stop"
turn_start tracked4 >/dev/null
printf '// AI dash \342\200\224 slop\n' >>"$repo/src/tracked.ts"
check "stop-check catches AI em-dash in code" "$(stop | jq -r .decision)" "continue"
check "turn 4 ends cleanly" "$(stop | jq -r .decision)" "stop"

# Project-reference tsconfig ("files": []) invokes tsc -p <ref> --noEmit, never tsc -b --noEmit.
mkdir -p "$repo/node_modules/.bin"
cat >"$repo/node_modules/.bin/tsc" <<'EOF'
#!/bin/sh
for arg in "$@"; do
  if [ "$arg" = "-b" ]; then
    echo "error TS5094: Compiler option '--noEmit' may not be used with '--build'."
    exit 1
  fi
done
exit 0
EOF
chmod +x "$repo/node_modules/.bin/tsc"
printf 'node_modules\n' >"$repo/.gitignore"
printf '{"files":[],"references":[{"path":"./tsconfig.app.json"}]}\n' >"$repo/tsconfig.json"
printf '{}\n' >"$repo/tsconfig.app.json"
turn_start refcheck >/dev/null
printf 'export const ok = 1;\n' >"$repo/src/ref.ts"
check "stop-check checks tsconfig references without tsc -b --noEmit" "$(stop | jq -r .decision)" "stop"

# A linter that always fails: two holds, then the turn ends.
printf '#!/bin/sh\necho "lint says no"\nexit 1\n' >"$repo/node_modules/.bin/eslint"
printf '#!/bin/sh\necho "src/a.ts(1,1): error TS2322"\nexit 1\n' >"$repo/node_modules/.bin/tsc"
chmod +x "$repo/node_modules/.bin/eslint" "$repo/node_modules/.bin/tsc"
printf '{}\n' >"$repo/tsconfig.json"
turn_start three >/dev/null
printf 'export const a = 1;\n' >"$repo/src/a.ts"
stop >"$scratch/stop.json"
check "stop-check reports lint" "$(jq -r .reason "$scratch/stop.json" | grep -c 'lint says no')" "1"
check "stop-check reports type errors" "$(jq -r .reason "$scratch/stop.json" | grep -c 'error TS2322')" "1"
check "the second hold asks for the warning" "$(stop | jq -r .reason | grep -c 'was not re-checked')" "1"
check "the third stop ends the turn" "$(stop | jq -r .decision)" "stop"
turn_start four >/dev/null
printf 'export const b = 1;\n' >"$repo/src/b.ts"
check "a subagent's stop is not checked" "$(stop_with '{"conversationId":"child"}' | jq -r .decision)" "stop"
check "a canceled turn is not checked" "$(stop_with '{"terminationReason":"USER_CANCELED"}' | jq -r .decision)" "stop"
check "a custom-hook terminated turn is not checked" "$(stop_with '{"terminationReason":"TERMINAL_CUSTOM_HOOK"}' | jq -r .decision)" "stop"

# Monorepo stack-rules discovery from a subdirectory (sibling package.json + nested Cargo.toml).
mono="$scratch/mono"
mkdir -p "$mono/apps/web" "$mono/packages/api" "$mono/services"
git -C "$mono" init -q
printf '{"dependencies":{"next":"16.0.0"}}\n' >"$mono/apps/web/package.json"
printf '{"dependencies":{"@nestjs/core":"11.0.0"}}\n' >"$mono/packages/api/package.json"
git -C "$mono" add -A
check "stack-rules finds sibling package from subdir" "$(cd "$mono/apps/web" && "$hooks/stack-rules.sh" | grep -c '^# NestJS')" "1"

# `stack-rules.sh` reads Cargo.toml through cargo, so this needs a machine with Rust.
if cargo --version >/dev/null 2>&1; then
  cargo new -q --vcs none "$scratch/rust-app" && printf 'tokio = "1"\n' >>"$scratch/rust-app/Cargo.toml"
  check "stack-rules picks tokio from Cargo.toml" "$(cd "$scratch/rust-app" && "$hooks/stack-rules.sh" | grep -c '^# Tokio')" "1"
  cargo new -q --vcs none "$mono/services/worker" && printf 'axum = "0.8"\n' >>"$mono/services/worker/Cargo.toml"
  git -C "$mono" add services/worker/Cargo.toml
  check "stack-rules picks nested Cargo.toml in polyglot repo" "$(cd "$mono/apps/web" && "$hooks/stack-rules.sh" | grep -c '^# Axum')" "1"
fi

# 4. Every hook also answers with JSON where there is no repo.
for dir in "$HOME" / /tmp ""; do
  for hook in session-context.sh turn-start.sh stop-check.sh; do
    check "$hook runs in '$dir'" "$(jq -cn --arg cwd "$dir" '{conversationId: "w", cwd: $cwd, workspacePaths: [], lastUserInput: "x"}' | run "$hook" 2>&1 | jq -r type)" "object"
  done
done

printf '\n%s failed\n' "$failures"
[ "$failures" -eq 0 ]
