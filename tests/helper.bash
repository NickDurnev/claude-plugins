# Shared fixture: a project with one unscoped rule, two scoped ones, and a rule
# whose glob matches nothing. Mirrors the shapes seen in the wild.
setup_fixture() {
  FIX="$BATS_TEST_TMPDIR/proj"
  mkdir -p "$FIX/.claude/rules/api" "$FIX/src/api" "$FIX/app/widgets"
  cat > "$FIX/.claude/rules/always.md" <<'R'
---
name: always
description: loads by itself
---
UNSCOPED-BODY
R
  cat > "$FIX/.claude/rules/py.md" <<'R'
---
name: py
description: python files
paths:
  - "**/*.py"
---
PY-BODY
R
  cat > "$FIX/.claude/rules/api/api-rules.md" <<'R'
---
name: api-rules
description: inline paths form, as filed in issue 16853
paths: src/api/**, lib/api/**
---
API-BODY
R
  cat > "$FIX/.claude/rules/dead.md" <<'R'
---
name: dead
description: a glob that matches nothing here
paths:
  - "**/models/**/*.py"
---
DEAD-BODY
R
  touch "$FIX/src/api/routes.ts" "$FIX/app/widgets/models.py"
  export CLAUDE_PLUGIN_DATA="$BATS_TEST_TMPDIR/data"
}

payload() { jq -nc --arg c "$1" --arg d "${2:-$FIX}" --arg s "${3:-s1}" \
  '{session_id:$s,cwd:$d,tool_input:{command:$c}}'; }

inject() { payload "$@" | sh "$SCRIPTS/bashrules.sh"; }

context() { inject "$@" | jq -r '.hookSpecificOutput.additionalContext // ""'; }
