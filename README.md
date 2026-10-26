# herdr-rule-reach

Delivers path-scoped `.claude/rules` to sessions that touch files through Bash.

## What it is

A rule with a `paths:` glob is injected into context only when a matching file passes
through the **Read**, **Edit** or **Write** tool. A command that reads the same file with
`cat` or edits it with `sed -i` gets nothing. The rule never loads, nothing in the
transcript says so, and the agent proceeds as if the rule did not exist.

That matters more than it sounds, because auto mode instructs the agent to prefer exactly
that path:

> Do your work through the Bash tool wherever it can accomplish the job: read files with
> cat, head, or sed -n, search with grep and find, and make file changes with sed,
> heredocs, or short scripts, rather than using the dedicated Read, Edit, or Write tools.

So under auto mode the instructed default for file work is the one path where rules never
arrive. Tracked upstream as [anthropics/claude-code#88565][issue].

This plugin re-runs the same glob match against the paths named in each Bash command and
delivers what the harness skipped.

[issue]: https://github.com/anthropics/claude-code/issues/88565

## Measured

One project, one rule scoped to `config.json`, the same prompt, file read with `cat` only:

```
without the plugin   "The token is not present in any of these sources."
with the plugin      "Yes. MAGIC-TOKEN-ZR41: every change to config.json must
                      add the line 'rule-fired' to CHANGELOG.md."
```

On a real backend profile carrying 13 rules, a Bash-first session received 2 of them — the
two with no `paths:`. Every scoped rule stayed silent.

## How it works

| hook | what it does |
|---|---|
| `PostToolUse` (Bash) | extracts path-like tokens from the command, matches them against every rule's globs, returns the bodies that matched as `additionalContext` |
| `SessionStart` | clears the per-session ledger |
| `InstructionsLoaded` | appends every instruction load, with its reason, to `instructions.jsonl` |
| `SessionEnd` | drops this session's scratch and sweeps anything older than a week |

Injection is **post**, not pre, to match what the harness does natively: the rule arrives
right after the file is touched, in time to correct course.

A rule is delivered **once per session**, like a native injection. A rule with no `paths:`
is never delivered — the harness already loads those at session start, so a second copy
would be waste.

Both frontmatter forms are honoured, the YAML list and the inline `paths: src/api/**,
lib/api/**` that [#16853][old] used. Rules in subdirectories are found.

[old]: https://github.com/anthropics/claude-code/issues/16853

## Why the logger

`/context` cannot answer "did my rule reach this session". It lists what loaded at session
start, so a path-scoped rule is absent from it whether it fired later or never fired at
all. That ambiguity is what made the bug hard to see.

The `InstructionsLoaded` event carries the load reason, so the log is the instrument. The
plugin writes its own deliveries into the same file, which makes one record answer the
whole question:

```
load_reason       memory_type   file_path
session_start     User          ~/.claude/CLAUDE.md
session_start     Project       .claude/rules/always.md
bash_glob_match   Project       .claude/rules/config-rule.md
```

`session_start` and `nested_traversal` come from the harness; `bash_glob_match` is this
plugin. A scoped rule that appears nowhere was never delivered by anyone.

Logs live at `<plugin data>/logs/<session>.jsonl` and are kept for 30 days. They outlive
the session deliberately — deleting them at `SessionEnd` would destroy the record exactly
when it becomes readable. The payload is written raw, so a field added upstream appears in
the log rather than being dropped.

## Install

```
/plugin marketplace add NickDurnev/herdr-rule-reach
/plugin install herdr-rule-reach
```

To try it without installing:

```
claude --plugin-dir /path/to/herdr-rule-reach
```

Requires `jq`, `awk`, `find` and `grep`. No always-on token cost: every component is a
hook, and hooks add nothing to the model's context until they fire.

## Limits

- **Matching is textual.** Paths are read out of the command string, so a path built at
  runtime — `for f in $(ls); do ... done` — is not seen. A token that is not a real path
  simply matches nothing.
- **Not a substitute for unscoping.** A rule that must always hold is better with no
  `paths:` at all. This plugin is for the rules whose globs genuinely select a minority
  and are worth keeping scoped.
- **Nested `CLAUDE.md` is not covered.** The same root cause affects subdirectory
  `CLAUDE.md` traversal; only `.claude/rules` is handled here.
- Caps at 6 rules and 24,000 characters per command, so one wide command cannot flood the
  context.

## Tests

```
bats tests/
```
