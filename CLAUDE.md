# Working on herdr-rule-reach

POSIX `sh`, bash 3.2 compatible. No bashisms — this runs wherever Claude Code runs.

`scripts/common.sh` is sourced, never executed. Helpers are prefixed `hrr_`.

Three things that are easy to get wrong here:

1. **`set -f` is load-bearing.** The values read out of a rule's `paths:` are glob
   patterns. Without `set -f`, an unquoted `**/*.py` in a `for` list is expanded by the
   shell against the working directory before it is ever matched.
2. **A `while` loop in a pipeline is a subshell.** Any variable it sets is lost. That is
   why `hrr_rule_ere` joins every glob into one alternation and the caller runs a single
   `grep`.
3. **The ledger is per session, and only `SessionStart` clears it.** Truncating it in the
   PostToolUse path would deliver the same rule on every command.

Changes need a test in `tests/`. Run `bats tests/` before committing.
