#!/usr/bin/env bash
# PreToolUse hook (read_file, write_file, edit_file). Read-only architect mode:
#
#   1. Denied: all write_file and edit_file calls, and reading env, key, or credential files.
#   2. Allowed (passed to Antigravity's own permissions): reading any other file, including specs outside the workspace.
set -u
. "$(dirname "$0")/common.sh"
trap deny_unless_decided EXIT

tool=""
file_path=""
if command -v jq >/dev/null 2>&1; then
  {
    IFS= read -r -d '' tool || true
    IFS= read -r -d '' file_path || true
  } < <(jq -j '[
    (.toolCall.name // ""),
    (.toolCall.args.Path // "")
  ] | map(tostring + "\u0000") | add' <<<"$input" 2>/dev/null || true)
fi
[ -n "$tool" ] && [ -n "$file_path" ] || decide deny "The file guard found no file path in this call, so it denied it. Tell the user."
file_path=$(normalize_path "$file_path")

# 1. Sensitive files, checked on the basename and on any path segment. Example env files hold no secrets.
case "$(basename "$file_path")" in
  .env.example | .env.sample | .env.template) ;;
  .env | .env.*) decide deny "$file_path is an environment file and stays out of the session. Read .env.example for variable names, or ask the user." ;;
  .npmrc | .netrc | .envrc | .envrc.* | .git-credentials | .pypirc | .pgpass | .my.cnf | *.pem | *.key | *.p12 | *.pfx | *.jks | *.keystore | id_rsa* | id_ed25519* | id_ecdsa* | id_dsa* | *service-account*.json) decide deny "$file_path is a credential file and stays out of the session. Ask the user." ;;
esac
case "$file_path" in
  "$HOME"/.ssh | "$HOME"/.ssh/* | "$HOME"/.aws | "$HOME"/.aws/* | "$HOME"/.config/gh/hosts.yml | "$HOME"/.docker/config.json | "$HOME"/.kube/config) decide deny "$file_path is a credential file and stays out of the session. Ask the user." ;;
esac

# 2. Architect mode is strictly read-only: non-secret reads pass (including external spec notes), all writes deny.
[ "$tool" = read_file ] && decide allow
decide deny "Antigravity is configured for read-only architectural review. Present the finding or directive to the user instead of editing $file_path."
