# Sourced by every hook. Reads the hook input from stdin and sets what all of them need.
# Antigravity runs hooks from the folder that holds `hooks.json`, not from the project, and may pass a trimmed environment,
# so the project directory comes from the input and `path`, the PATH install.sh ran with, is searched last.

setup_home=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export HOME="${HOME:-$(cd "$setup_home/../.." && pwd)}"
export PATH="${PATH:-/usr/bin:/bin}:$(cat "$setup_home/path" 2>/dev/null)"

input=$(cat)
field() { jq -r "($1) // empty" <<<"$input" 2>/dev/null; }
# A subagent has its own `conversationId`; its edits count toward the conversation that started it when `rootConversationId` is provided.
conversation_id=""
session_id=""
project_dir=""
if command -v jq >/dev/null 2>&1; then
  {
    IFS= read -r -d '' conversation_id || true
    IFS= read -r -d '' session_id || true
    IFS= read -r -d '' project_dir || true
  } < <(jq -j '[
    (.conversationId // ""),
    (.rootConversationId // .conversationId // ""),
    ([.cwd, .workspacePaths[0]?] | map(select(. != null and . != "")) | first // "")
  ] | map(tostring + "\u0000") | add' <<<"$input" 2>/dev/null || true)
fi
state="${TMPDIR:-/tmp}/antigravity"

# Resolve `file://`, leading `~`, relative paths, `.`, and `..` textually, since the target file may not exist yet.
normalize_path() {
  local path="${1#file://}"
  case "$path" in
    "~" | "~/"*) path="$HOME${path#\~}" ;;
    /*) ;;
    *) path="${project_dir:-.}/$path" ;;
  esac
  local part
  local -a parts kept=()
  IFS='/' read -r -a parts <<<"$path"
  for part in ${parts[@]+"${parts[@]}"}; do
    case "$part" in
      '' | .) ;;
      ..) [ "${#kept[@]}" -gt 0 ] && unset "kept[$((${#kept[@]} - 1))]" ;;
      *) kept+=("$part") ;;
    esac
  done
  [ "${#kept[@]}" -gt 0 ] || { printf '/\n'; return; }
  local IFS=/
  printf '/%s\n' "${kept[*]}"
}

# For the guards. Antigravity's documentation says a hook that fails is ignored, so a guard always exits 0 and prints a decision,
# and a guard that ends without one, for any reason, denies the call.
decided=""
decide() {
  jq -cn --arg decision "$1" --arg reason "${2:-}" '{decision: $decision} + (if $reason == "" then {} else {reason: $reason} end)' && decided=1
  exit 0
}
deny_unless_decided() {
  [ -n "$decided" ] || printf '{"decision":"deny","reason":"The setup guard could not check this call. Tell the user to check that jq is installed and to rerun install.sh."}\n'
  exit 0
}
