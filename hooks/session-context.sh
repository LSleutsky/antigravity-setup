#!/usr/bin/env bash
# SessionStart hook: adds the repo's context file and its framework rules to the conversation.
# The context file is keyed by hooks/repo-key.sh (origin repo name, else folder name):
#
#   ~/.gemini/setup/context/<key>.md   state, written by /map and /note (injected whole)
set -u
. "$(dirname "$0")/common.sh"

cd "${project_dir:-$HOME}" || exit 0
repo_key=$("$setup_home/hooks/repo-key.sh")
context="$setup_home/context/${repo_key}.md"
{
  if [ -f "$context" ]; then
    printf 'Project context for %s:\n' "$repo_key"
    cat "$context"
    printf '\n'
  fi
  "$setup_home/hooks/stack-rules.sh"
} | jq -Rsc 'if . == "" then {} else {injectSteps: [{systemMessage: {systemMessage: .}}]} end'
