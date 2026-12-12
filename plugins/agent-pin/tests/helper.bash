# Shared fixture: a project that installs three agents and maps two kinds of
# work onto them, with a default for everything else.
setup_fixture() {
  FIX="$BATS_TEST_TMPDIR/proj"
  mkdir -p "$FIX/.claude/agents" "$FIX/src/deep/nested"
  for a in proj-reviewer proj-qa proj-engineer; do
    printf -- '---\nname: %s\ndescription: %s\n---\nbody\n' "$a" "$a" \
      > "$FIX/.claude/agents/$a.md"
  done
  cat > "$FIX/.claude/agent-pin.json" <<'J'
{
  "rules": [
    { "match": "review|diff|pull request", "agent": "proj-reviewer" },
    { "match": "\\btests?\\b|pytest|coverage", "agent": "proj-qa" },
    { "match": "ghost", "agent": "proj-ghost" }
  ],
  "default": "proj-engineer"
}
J
  export CLAUDE_PLUGIN_DATA_DIR="$BATS_TEST_TMPDIR/data"
}

# $1 description, $2 prompt, $3 subagent_type, $4 cwd
# $3 defaults only when it is absent, so a caller can pass "" on purpose.
payload() { jq -nc \
  --arg d "$1" --arg p "${2:-}" --arg s "${3-general-purpose}" \
  --arg c "${4:-$FIX}" \
  '{session_id:"s1",cwd:$c,
    tool_input:{description:$d,prompt:$p,subagent_type:$s}}'; }

pin() { payload "$@" | sh "$SCRIPTS/pin.sh"; }

# The agent the dispatch would actually run as, or "" when nothing is rewritten.
target() { pin "$@" | jq -r '.hookSpecificOutput.updatedInput.subagent_type // ""'; }
