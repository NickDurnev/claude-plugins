# agent-pin

Rewrites a `general-purpose` subagent dispatch to the project's own agent,
before the dispatch runs.

## The problem

A profile can install eight agents and still see the session dispatch
`general-purpose`. Selection is a model decision made from the agent's
`description`, so it is a probability, not a guarantee. Measured over 96 runs on
one project profile:

| Moment | Named agent chosen |
|---|---|
| "delegate an implementation" | 8/8 |
| "delegate verification" | 8/8 |
| "delegate a review" | 2/10 |
| plan execution, many dispatches | 19/31 |

Better descriptions move those numbers. In the best arm measured, 6 of 34
dispatches still went to `general-purpose`. Wording cannot reach certainty.

## What this does

One hook, `PreToolUse` on `Task|Agent`:

1. If `subagent_type` is not `general-purpose`, do nothing. An explicit choice -
   the model's or the user's - is never overridden.
2. Read `.claude/agent-pin.json` from the project root.
3. Match the dispatch description and prompt against the ordered rules. The
   first match wins. If none match, use `default`.
4. If the project does not install that agent, do nothing. `updatedInput` is
   schema checked, and an unknown type would fail the dispatch.
5. Return the corrected input as `hookSpecificOutput.updatedInput`.

Result on a live dispatch:

    tool_use.subagent_type     general-purpose
    toolUseResult.agentType    aip--projects-pixmoto--pixmoto-reviewer

## Install

    /plugin marketplace add NickDurnev/claude-plugins
    /plugin install agent-pin@nickdurnev-plugins

To try it without installing:

    claude --plugin-dir /path/to/agent-pin

Then put a map at `.claude/agent-pin.json` in the project. See
`agent-pin.example.json`. `match` is an extended regular expression, tested
case-insensitively.

## Reading the result

`tool_use.subagent_type` in a transcript records what the **model** chose.
Only `toolUseResult.agentType` records what **ran**. Without a hook the two
agree, which is why the difference is easy to miss. Count `agentType`.

The hook also logs each rewrite to
`~/.claude/plugins/data/agent-pin*/logs/<session>.jsonl`.

## Limits

- It cannot make a session delegate. A short session does the work itself, and
  there is nothing to pin. Delegation, not selection, is the larger gap.
- The rules match text. A dispatch whose description says nothing about the
  work falls through to `default`.
- `default` is a real commitment: every unmatched dispatch becomes that agent.
  Leave it out to pin only what the rules name.

## Tests

    bats tests/
