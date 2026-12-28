#!/usr/bin/env bash
# PreInvocation hook: snapshot the repo's uncommitted state so stop-check.sh can measure only this turn's changes,
# whatever tool made them (a file tool or a shell command).
# It runs before every model call. A turn starts when the prompt differs from the one recorded, or none is recorded because
# stop-check.sh cleared the last turn; every other call changes nothing.
# Snapshot lines: "added<TAB>removed<TAB>path" from git numstat for tracked files, "U<TAB>lines<TAB>path" for untracked ones.
set -u
. "$(dirname "$0")/common.sh"
printf '{}\n'

[ -n "$session_id" ] && [ "$conversation_id" = "$session_id" ] || exit 0
inv_num=""
user_input=""
if command -v jq >/dev/null 2>&1; then
  {
    IFS= read -r -d '' inv_num || true
    IFS= read -r -d '' user_input || true
  } < <(jq -j '[(.invocationNum // 0), (.lastUserInput // "")] | map(tostring + "\u0000") | add' <<<"$input" 2>/dev/null || true)
fi
if [ "${inv_num:-0}" -gt 0 ] && [ -f "$state-prompt-$session_id" ]; then
  exit 0
fi
prompt_sum=$(printf '%s' "$user_input" | cksum)
[ "$(cat "$state-prompt-$session_id" 2>/dev/null)" != "$prompt_sum" ] || exit 0

rm -f "$state"-*-"$session_id"
printf '%s\n' "$prompt_sum" >"$state-prompt-$session_id"
if [ -n "$project_dir" ] && root=$(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null); then
  {
    git -C "$root" -c core.quotepath=false -c diff.relative=false diff --no-ext-diff --no-textconv --no-color --numstat HEAD -- 2>/dev/null
    git -C "$root" ls-files --others --exclude-standard | while IFS= read -r path; do
      printf 'U\t%s\t%s\n' "$(grep -Ic '' "$root/$path" 2>/dev/null)" "$path"
    done
  } >"$state-snapshot-$session_id"
  git -C "$root" -c core.quotepath=false -c diff.mnemonicPrefix=false -c diff.noprefix=false -c diff.relative=false diff --no-ext-diff --no-textconv --no-color --src-prefix=a/ --dst-prefix=b/ -U0 HEAD -- >"$state-diff-$session_id" 2>/dev/null || true
fi
