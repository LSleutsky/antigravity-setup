#!/usr/bin/env bash
# PreToolUse hook (read_file, write_file, edit_file). Three outcomes:
#
#   1. Denied: reading or writing an env, key or credential file, and writing a lockfile, anything under .git/, or Antigravity's
#      hooks.json and settings.json. These change only by the user's hand or their own tool.
#   2. Asked: writing a migration, a file of the installed setup, or a path outside the working directories.
#   3. Allowed, which leaves the call to Antigravity's own permissions: everything else.
set -u
. "$(dirname "$0")/common.sh"
trap deny_unless_decided EXIT

# Resolve a leading `~`, `.` and `..` as text, since the file may not exist yet.
normalize() {
  local path="$1"
  case "$path" in
    "~" | "~/"*) path="$HOME${path#\~}" ;;
  esac
  local part
  local -a parts
  local -a kept=()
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

tool=$(field '.toolCall.name')
file_path=$(field '.toolCall.args.Path')
[ -n "$tool" ] && [ -n "$file_path" ] || decide deny "The file guard found no file path in this call, so it denied it. Tell the user."
file_path="${file_path#file://}"
case "$file_path" in
  /* | "~" | "~/"*) ;;
  *) file_path="$project_dir/$file_path" ;;
esac
file_path=$(normalize "$file_path")

# 1. Sensitive files, checked on the basename and on any path segment. Example env files hold no secrets.
case "$(basename "$file_path")" in
  .env.example | .env.sample | .env.template) ;;
  .env | .env.*) decide deny "$file_path is an environment file and stays out of the session. Read .env.example for variable names, or say what must change and stop; the user edits it." ;;
  .npmrc | .netrc | .envrc | .git-credentials | *.pem | *.key | *.p12 | id_rsa* | id_ed25519*) decide deny "$file_path is a credential file and stays out of the session. Ask the user." ;;
esac
case "$file_path" in
  "$HOME"/.ssh/* | "$HOME"/.aws/* | "$HOME"/.config/gh/hosts.yml | "$HOME"/.docker/config.json | "$HOME"/.kube/config) decide deny "$file_path is a credential file and stays out of the session. Ask the user." ;;
esac
[ "$tool" != read_file ] || decide allow

case "$(basename "$file_path")" in
  package-lock.json | pnpm-lock.yaml | yarn.lock | bun.lock | bun.lockb | Cargo.lock | go.sum | uv.lock | poetry.lock) decide deny "$file_path is a lockfile. It changes only through the package manager; say what must change and stop." ;;
esac
case "$file_path" in
  */.git/*) decide deny "$file_path is inside .git. Say what must change and stop." ;;
  "$HOME"/.gemini/config/hooks.json | "$HOME"/.gemini/antigravity-cli/settings.json | */.agents/hooks.json) decide deny "$file_path is an Antigravity settings file. Say what must change and why, then stop; the user edits it." ;;
  */migrations/* | */migration/*) decide force_ask "$file_path is a migration. Approve only if you asked for this migration." ;;
esac

# 2. Location.
artifacts=$(field '.artifactDirectoryPath')
case "$file_path" in
  "$setup_home"/context/* | "$setup_home"/worklogs/* | "$setup_home"/docs/*) decide allow ;;
  "${artifacts:-/dev/null}"/*) decide allow ;;
  "$setup_home"/* | "$HOME"/.gemini/AGENTS.md | "$HOME"/.gemini/config/*) decide force_ask "$file_path is part of the installed setup; the next bash install.sh overwrites it. Approve for a one-off, or change it in the setup repo." ;;
esac
tmp_dir=$(normalize "${TMPDIR:-/tmp}")
allowed_dirs=("$tmp_dir" "/private$tmp_dir" /tmp /private/tmp)
while IFS= read -r dir; do
  [ -n "$dir" ] || continue
  allowed_dirs+=("$(normalize "$dir")")
  # A session launched in a monorepo package may still edit the repo root.
  repo_root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) && allowed_dirs+=("$(normalize "$repo_root")")
done < <(field '[.cwd, .workspacePaths[]?] | map(strings) | join("\n")')
for allowed in "${allowed_dirs[@]}"; do
  case "$file_path" in
    "$allowed" | "$allowed"/*) decide allow ;;
  esac
done

# `ask` respects an "Always Allow" the user already gave; the other prompts are `force_ask`, which does not.
decide ask "$file_path is outside the working directories. Approve this write, or run /add-dir $(dirname "$file_path") to allow the directory for this session."
