> **Moved.** This repository now lives at [automazeio/claude-plugins](https://github.com/automazeio/claude-plugins), and the marketplace is renamed to `automaze-plugins`. This copy is archived and no longer updated.

# claude-plugins

Claude Code plugins that close gaps in how a session reaches its own configuration.

Both plugins here come from the same finding: a project can install rules and agents,
see them listed, and still run a session where none of them take effect. Neither gap
announces itself in the transcript, which is what makes them worth a plugin rather than
a note in `CLAUDE.md`.

## Install

```
/plugin marketplace add NickDurnev/claude-plugins
/plugin install rule-reach@nickdurnev-plugins
/plugin install agent-pin@nickdurnev-plugins
```

Install either one on its own; they share nothing and do not depend on each other.

## The plugins

### [rule-reach](plugins/rule-reach)

A rule with a `paths:` glob reaches the session only when a matching file passes through
Read, Edit or Write. The same file read with `cat` delivers nothing, and nothing says so.
Auto mode instructs the agent to prefer exactly that path, so the instructed default for
file work is the one path where scoped rules never arrive.

The plugin re-runs the glob match against the paths named in each Bash command, and
delivers what the harness skipped. On a backend profile carrying 13 rules, a Bash-first
session received 2 of them before the plugin, and all 13 after.

### [agent-pin](plugins/agent-pin)

Which subagent runs is a model decision read from the agent's `description`, so it is a
probability. Across 96 measured runs on one profile, a review dispatch chose the project's
own reviewer 2 times in 10. Rewriting the descriptions raised that to 9 in 10, and no
wording reached certainty.

The plugin rewrites a `general-purpose` dispatch to the agent the project names for that
kind of work, before the dispatch runs. An explicit choice is never overridden.

## Layout

```
.claude-plugin/marketplace.json   the marketplace manifest, listing both plugins
plugins/rule-reach/               hooks, scripts, tests, README
plugins/agent-pin/                hooks, scripts, tests, README
```

Each plugin keeps its own `plugin.json` and version. A plugin's version in
`marketplace.json` must match its own manifest, or an install resolves to the wrong tree.

Every component is a hook. Hooks cost nothing in the model's context until they fire, so
installing both adds no always-on tokens.

## Requirements

`jq`, `awk`, `grep` and a POSIX `sh`. `rule-reach` also uses `find`.

## Tests

```
bats plugins/rule-reach/tests
bats plugins/agent-pin/tests
```

## Licence

MIT.
