#!/usr/bin/env bash
# Builds the read-only Antigravity architecture-adversary setup in ~/.gemini from this repo.
# Run after cloning, and again after any change here.
#
# Owned by this repo, replaced every run:
#   1. ~/.gemini/AGENTS.md
#   2. ~/.gemini/config/skills/<name> for every skill in this repo (and removes previously installed repo skills, agents, and rules)
#   3. The "setup" entry of ~/.gemini/config/hooks.json
#   4. This repo's rules in permissions.allow and permissions.deny of ~/.gemini/antigravity-cli/settings.json
#   5. ~/.gemini/setup/hooks/, rules/, stacks/, path (the PATH this ran with) and settings.json (the rules last installed)
#
# Machine-local, never touched:
#   1. Any skill, agent, or rule not installed by this repo, and every other entry of hooks.json
#   2. Every other key and permission rule in settings.json, and everything else in ~/.gemini

set -eu

repo_dir=$(cd "$(dirname "$0")" && pwd)
gemini="$HOME/.gemini"
config="$gemini/config"
setup="$gemini/setup"
cli_settings="$gemini/antigravity-cli/settings.json"
backups="$HOME/.antigravity-setup-backups"
manifest="$setup/manifest"

command -v jq >/dev/null 2>&1 || { echo "jq is required. Install it and rerun." >&2; exit 1; }
command -v git >/dev/null 2>&1 || { echo "git is required. Install it and rerun." >&2; exit 1; }

mkdir -p "$config/skills" "$setup" "$gemini/antigravity-cli" "$backups"

# Both JSON files are merged before anything is replaced, so a file jq cannot merge stops the run with the setup untouched.
json_or_empty() { if [ -s "$1" ]; then cat "$1"; else echo '{}'; fi; }
merged_hooks=$(json_or_empty "$config/hooks.json" | jq --slurpfile repo "$repo_dir/hooks.json" --arg home "$HOME" '
  . + ($repo[0] | walk(if type == "string" then sub("^~/"; $home + "/") else . end))') ||
  { echo "$config/hooks.json could not be merged. Fix or remove it and rerun; nothing was changed." >&2; exit 1; }
# Antigravity's permission rules take absolute paths. The rules the last run installed are removed first, so one deleted from this repo is deleted here too.
new_rules=$(jq --arg home "$HOME" '.permissions | map_values(map(sub("\\(~/"; "(" + $home + "/")))' "$repo_dir/settings.json")
old_rules=$(json_or_empty "$setup/settings.json")
merged_settings=$(json_or_empty "$cli_settings" | jq --argjson new "$new_rules" --argjson old "$old_rules" '
  reduce ("allow", "deny") as $list (.; .permissions[$list] = ((.permissions[$list] // []) - ($old[$list] // []) - $new[$list] + $new[$list]))') ||
  { echo "$cli_settings could not be merged. Fix or remove it and rerun; nothing was changed." >&2; exit 1; }

# A folder of its own for every run: into a shared one, cp would write through a link that the earlier run backed up.
backup=$(mktemp -d "$backups/$(date +%Y%m%d-%H%M%S).XXXXXX")
for owned in AGENTS.md config/hooks.json config/skills config/agents config/rules antigravity-cli/settings.json setup; do
  [ ! -e "$gemini/$owned" ] || { mkdir -p "$backup/$(dirname "$owned")" && cp -RP "$gemini/$owned" "$backup/$owned"; }
done
find "$backups" -mindepth 1 -maxdepth 1 -type d | sort -r | tail -n +6 | while IFS= read -r old_backup; do
  rm -rf "$old_backup"
done

# Remove what the last run installed, so any skill, agent, or rule deleted from this repo is deleted here too.
if [ -f "$manifest" ]; then
  while IFS= read -r owned; do
    case "$owned" in
      *..*) ;;
      skills/?* | agents/?*.md | rules/?*.md) rm -rf "${config:?}/$owned" ;;
    esac
  done <"$manifest"
  rmdir "$config/agents" "$config/rules" 2>/dev/null || true
fi

rm -rf "$setup/hooks" "$setup/rules" "$setup/stacks"
cp -RP "$repo_dir/hooks" "$repo_dir/rules" "$repo_dir/stacks" "$setup/"
chmod +x "$setup"/hooks/*.sh
clean_path=$(printf '%s' "$PATH" | tr ':' '\n' | { grep -Ev '(^/tmp(/|$)|^/private/tmp(/|$)|/\.?venv/bin$|/node_modules/\.bin$)' || true; } | paste -s -d ':' -)
printf '%s\n' "${clean_path:-$PATH}" >"$setup/path"

# Omarchy links AGENTS.md to the file every agent shares; cp would write through a link and overwrite its target.
[ ! -L "$gemini/AGENTS.md" ] || rm -f "$gemini/AGENTS.md"
cp "$repo_dir/AGENTS.md" "$gemini/AGENTS.md"

: >"$manifest.tmp"
for item in "$repo_dir/skills"/*; do
  [ -e "$item" ] || continue
  name="skills/$(basename "$item")"
  rm -rf "${config:?}/$name"
  cp -RP "$item" "$config/$name"
  echo "$name" >>"$manifest.tmp"
done
mv "$manifest.tmp" "$manifest"

# Written beside the target, then moved over it, so a run that stops midway leaves the old file whole.
write_json() {
  printf '%s\n' "$2" >"$1.tmp"
  chmod 600 "$1.tmp"
  mv "$1.tmp" "$1"
}
write_json "$config/hooks.json" "$merged_hooks"
write_json "$cli_settings" "$merged_settings"
write_json "$setup/settings.json" "$new_rules"

for extra in "$gemini/GEMINI.md" "$config/AGENTS.md" "$config/GEMINI.md"; do
  [ ! -s "$extra" ] || echo "note: Antigravity also loads $extra in every session; delete any rules there that repeat or contradict AGENTS.md"
done
echo "installed into $gemini (backup: $backup)"
echo "next: restart Antigravity, check 'Desktop App manual steps' in README.md if using the App, then run the live checks under Verify"
