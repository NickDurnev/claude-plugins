#!/usr/bin/env bats
load helper

setup() { SCRIPTS="$BATS_TEST_DIRNAME/../scripts"; setup_fixture; }

@test "a general-purpose dispatch is pinned to the agent the map names" {
  run target 'Review the diff on this branch'
  [ "$output" = "proj-reviewer" ]
}

@test "an explicit choice is never overridden" {
  run pin 'Review the diff' '' 'proj-qa'
  [ -z "$output" ]
}

@test "the first matching rule wins" {
  run target 'Review the tests in this pull request'
  [ "$output" = "proj-reviewer" ]
}

@test "a later rule matches when the earlier ones do not" {
  run target 'Run pytest and report coverage'
  [ "$output" = "proj-qa" ]
}

@test "matching is case-insensitive" {
  run target 'REVIEW THIS PULL REQUEST'
  [ "$output" = "proj-reviewer" ]
}

@test "the prompt is matched, not the description alone" {
  run target 'Do the thing' 'Start by reviewing the diff'
  [ "$output" = "proj-reviewer" ]
}

@test "an unmatched dispatch falls through to the default" {
  run target 'Add a column to the users table'
  [ "$output" = "proj-engineer" ]
}

@test "an agent the project does not install is refused" {
  run pin 'ghost in the machine'
  [ -z "$output" ]
}

@test "a project with no map is left alone" {
  rm "$FIX/.claude/agent-pin.json"
  run pin 'Review the diff'
  [ -z "$output" ]
}

@test "a directory that installs no agents is left alone" {
  rm -r "$FIX/.claude/agents"
  run pin 'Review the diff'
  [ -z "$output" ]
}

@test "the project root is found from a nested working directory" {
  run target 'Review the diff' '' 'general-purpose' "$FIX/src/deep/nested"
  [ "$output" = "proj-reviewer" ]
}

@test "the rewrite keeps every other field of the dispatch" {
  run pin 'Review the diff' 'the prompt body'
  [ "$(echo "$output" | jq -r '.hookSpecificOutput.updatedInput.prompt')" = "the prompt body" ]
  [ "$(echo "$output" | jq -r '.hookSpecificOutput.updatedInput.description')" = "Review the diff" ]
}

@test "the hook names itself, so the event is routed" {
  run pin 'Review the diff'
  [ "$(echo "$output" | jq -r '.hookSpecificOutput.hookEventName')" = "PreToolUse" ]
}

@test "a rewrite is logged" {
  pin 'Review the diff' >/dev/null
  run cat "$CLAUDE_PLUGIN_DATA_DIR/logs/s1.jsonl"
  [ "$(echo "$output" | jq -r '.to')" = "proj-reviewer" ]
}

@test "empty input is a no-op" {
  run sh "$SCRIPTS/pin.sh" < /dev/null
  [ -z "$output" ]
}
