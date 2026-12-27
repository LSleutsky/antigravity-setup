#!/usr/bin/env bash
# PostToolUse hook (write_file, edit_file): records every edited path, so lint and format run once, in stop-check.sh.
set -u
. "$(dirname "$0")/common.sh"

file_path=$(field '.toolCall.args.Path')
if [ -n "$session_id" ] && [ -n "$file_path" ]; then
  printf '%s\n' "$(normalize_path "$file_path")" >>"$state-edits-$session_id"
fi
printf '{}\n'
