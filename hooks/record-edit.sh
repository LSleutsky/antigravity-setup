#!/usr/bin/env bash
# PostToolUse hook (write_file, edit_file): records every edited path, so lint and format run once, in stop-check.sh.
set -u
. "$(dirname "$0")/common.sh"

file_path=$(field '.toolCall.args.Path')
if [ -n "$session_id" ] && [ -n "$file_path" ]; then
  case "$file_path" in
    /*) ;;
    *) file_path="$project_dir/$file_path" ;;
  esac
  printf '%s\n' "$file_path" >>"$state-edits-$session_id"
fi
printf '{}\n'
