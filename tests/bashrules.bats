#!/usr/bin/env bats
load helper

setup() { SCRIPTS="$BATS_TEST_DIRNAME/../scripts"; setup_fixture; }

@test "a scoped rule is delivered for a file the command reads" {
  run context 'cat app/widgets/models.py'
  [[ "$output" == *"PY-BODY"* ]]
}

@test "an unscoped rule is never delivered: the harness already loads it" {
  run context 'cat app/widgets/models.py'
  [[ "$output" != *"UNSCOPED-BODY"* ]]
}

@test "a glob that matches nothing stays silent" {
  run context 'cat app/widgets/models.py'
  [[ "$output" != *"DEAD-BODY"* ]]
}

@test "the inline 'paths: a, b' frontmatter form is honoured" {
  run context "sed -i '' 's/a/b/' src/api/routes.ts"
  [[ "$output" == *"API-BODY"* ]]
}

@test "a rule is delivered once per session" {
  context 'cat app/widgets/models.py' >/dev/null
  run inject 'cat app/widgets/models.py'
  [ -z "$output" ]
}

@test "a different session gets its own delivery" {
  context 'cat app/widgets/models.py' >/dev/null
  run context 'cat app/widgets/models.py' "$FIX" s2
  [[ "$output" == *"PY-BODY"* ]]
}

@test "a command that names no path delivers nothing" {
  run inject 'git status'
  [ -z "$output" ]
}

@test "a path outside the project is ignored" {
  run inject 'cat /etc/hosts'
  [ -z "$output" ]
}

@test "globs are matched, not expanded by the shell" {
  cd "$FIX"
  run context 'cat app/widgets/models.py'
  [[ "$output" == *"PY-BODY"* ]]
  [[ "$output" != *"routes.ts:"* ]]
}

@test "the rule arrives without its frontmatter, as a native injection does" {
  run context 'cat app/widgets/models.py'
  [[ "$output" != *"description:"* ]]
  [[ "$output" != *"paths:"* ]]
}

@test "a subdirectory rule is found" {
  run context 'cat src/api/routes.ts'
  [[ "$output" == *"API-BODY"* ]]
}

@test "the project root is found from a nested working directory" {
  run context 'cat models.py' "$FIX/app/widgets"
  [[ "$output" == *"PY-BODY"* ]]
}
