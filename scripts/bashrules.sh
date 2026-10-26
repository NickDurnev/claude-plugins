#!/bin/sh
# PostToolUse (Bash): deliver the path-scoped rules this command should have
# triggered.
#
# The harness fires rule injection off the Read, Edit and Write tools. A command
# that reads with `cat` or edits with `sed -i` touches the same file and gets
# nothing, so under auto mode - which instructs the agent to prefer exactly that
# shell path - a project's rules go silently undelivered
# (anthropics/claude-code#88565). This re-runs the same glob match against the
# paths named in the command and returns what matched.
#
# Post rather than Pre, to match what the harness does natively: the rule arrives
# right after the file is touched, in time to correct course.
#
# `set -f` is not optional. The globs read out of a rule's frontmatter are
# patterns, and an unquoted `**/*.py` in a `for` list would be expanded by the
# shell against the working directory before it was ever matched.
set -ef
. "$(dirname "$0")/common.sh"

payload=$(cat)
hrr_have jq || exit 0

session=$(printf '%s' "$payload" | hrr_json_get session_id)
cwd=$(printf '%s' "$payload" | jq -r '.cwd // empty')
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // empty')
[ -n "$session" ] && [ -n "$cwd" ] && [ -n "$cmd" ] || exit 0

root=$(hrr_project_root "$cwd") || exit 0
dir=$(hrr_state_dir "$session") || exit 0
ledger="$dir/injected"
[ -f "$ledger" ] || : > "$ledger"

paths=$(hrr_command_paths "$cmd" "$cwd" "$root")
[ -n "$paths" ] || exit 0

out=""; count=0; chars=0
# Nested rule directories are supported: #16853 used .claude/rules/api/.
find "$root/.claude/rules" -type f -name '*.md' 2>/dev/null | sort > "$dir/candidates"
while IFS= read -r rule; do
  [ -n "$rule" ] || continue
  name=${rule#"$root"/}
  grep -Fxq "$name" "$ledger" 2>/dev/null && continue

  # No `paths:` means the harness already loads it at session start. Leaving it
  # alone is the whole point - a second copy would be pure waste.
  ere=$(hrr_rule_ere "$rule")
  [ -n "$ere" ] || continue
  printf '%s\n' "$paths" | grep -Eq "$ere" || continue

  body=$(hrr_rule_body "$rule")
  [ -n "$body" ] || continue
  chars=$((chars + ${#body}))
  [ "$chars" -gt "$HRR_MAX_INJECT_CHARS" ] && break

  out="$out
Contents of $rule:

$body
"
  printf '%s\n' "$name" >> "$ledger"
  # Written into the same log the InstructionsLoaded hook keeps, with a reason of
  # our own, so one file answers "what reached this session" for both paths.
  if log=$(hrr_log_file "$session" 2>/dev/null); then
    jq -nc --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg s "$session" \
           --arg f "$rule" --arg c "$cwd" \
      '{hook_event_name:"BashGlobMatch",load_reason:"bash_glob_match",
        memory_type:"Project",session_id:$s,file_path:$f,cwd:$c,ts:$ts}' \
      >> "$log" 2>/dev/null || :
  fi
  count=$((count + 1))
  [ "$count" -ge "$HRR_MAX_RULES_PER_CALL" ] && break
done < "$dir/candidates"
rm -f "$dir/candidates"

[ -n "$out" ] || exit 0

# The wording mirrors the harness's own injection so the model reads it the same
# way it reads a native one.
jq -n --arg c "$out" '{
  hookSpecificOutput: {
    hookEventName: "PostToolUse",
    additionalContext: $c
  }
}'
exit 0
