#!/bin/sh
# PreToolUse on a subagent dispatch.
#
# Only an *unrouted* dispatch is touched - one that names a catch-all agent
# rather than a chosen one. An explicit choice - the model's or the user's - is
# left alone, so this never overrides a decision that was actually made.
#
# Claude Code has two built-in catch-alls: `general-purpose`, used when
# subagent_type is omitted, and `claude`, the default in FleetView when no agent
# name is typed. Both are unrouted. A harness that names its catch-all something
# else can say so in the map.
#
# The map lives in the project, at .claude/agent-pin.json:
#
#   { "rules": [ { "match": "review|diff|pull request", "agent": "..." } ],
#     "default": "...",
#     "unrouted": [ "general-purpose", "claude" ] }
#
# `match` is an extended regular expression, tested case-insensitively against
# the dispatch description and prompt. The first rule that matches wins.
set -ef

input=$(cat)
[ -n "$input" ] || exit 0

jq_get() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }

subagent=$(jq_get '.tool_input.subagent_type')
[ -n "$subagent" ] || exit 0

cwd=$(jq_get '.cwd')
[ -n "$cwd" ] || cwd=$(pwd)

# Walk up for the project root, the same way a session resolves .claude.
root=$cwd
while [ "$root" != "/" ]; do
  [ -d "$root/.claude/agents" ] && break
  root=$(dirname "$root")
done
[ -d "$root/.claude/agents" ] || exit 0

map="$root/.claude/agent-pin.json"
[ -f "$map" ] || exit 0

# Which dispatches count as unrouted. The map may override the built-in pair;
# an empty list turns the hook off for this project.
unrouted=$(jq -r '(.unrouted // ["general-purpose","claude"]) | join("|")' "$map" 2>/dev/null)
[ -n "$unrouted" ] || exit 0
printf '%s' "$subagent" | grep -qxE "$unrouted" || exit 0

haystack=$(jq_get '.tool_input.description')" "$(jq_get '.tool_input.prompt')
haystack=$(printf '%s' "$haystack" | tr '[:upper:]' '[:lower:]')

target=""
n=$(jq -r '.rules | length' "$map" 2>/dev/null) || exit 0
i=0
while [ "$i" -lt "$n" ]; do
  pattern=$(jq -r ".rules[$i].match" "$map")
  agent=$(jq -r ".rules[$i].agent" "$map")
  if printf '%s' "$haystack" | grep -qiE "$pattern"; then
    target=$agent
    break
  fi
  i=$((i + 1))
done
[ -n "$target" ] || target=$(jq -r '.default // empty' "$map")
[ -n "$target" ] || exit 0

# Never name an agent this project does not install: `updatedInput` is schema
# checked, and an unknown type would fail the dispatch outright.
[ -f "$root/.claude/agents/$target.md" ] || exit 0

printf '%s' "$input" | jq -c --arg t "$target" '
  { hookSpecificOutput: {
      hookEventName: "PreToolUse",
      updatedInput: (.tool_input | .subagent_type = $t)
  } }'

log_dir="${CLAUDE_PLUGIN_DATA_DIR:-$HOME/.claude/plugins/data/agent-pin}/logs"
mkdir -p "$log_dir" 2>/dev/null || exit 0
printf '{"ts":"%s","from":"general-purpose","to":"%s","desc":%s}\n' \
  "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$target" \
  "$(jq_get '.tool_input.description' | jq -Rs .)" \
  >> "$log_dir/$(jq_get '.session_id').jsonl" 2>/dev/null || true
exit 0
