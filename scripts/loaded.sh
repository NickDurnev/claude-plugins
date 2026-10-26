#!/bin/sh
# InstructionsLoaded: record every instruction file the harness loads, and why.
#
# `/context` cannot answer "did my rule reach this session" - it lists only what
# loaded at session start, so a path-scoped rule is absent from it whether it
# fired later or never fired at all. That ambiguity is what made #88565 hard to
# see. This event carries the load reason (session_start, path_glob_match,
# nested_traversal), so the log it writes is the instrument.
#
# Raw append, no schema assumptions: the payload is written as it arrives, so a
# field added upstream shows up in the log instead of being dropped.
set -ef
. "$(dirname "$0")/common.sh"
payload=$(cat)
hrr_have jq || exit 0
session=$(printf '%s' "$payload" | hrr_json_get session_id)
[ -n "$session" ] || exit 0
log=$(hrr_log_file "$session") || exit 0
printf '%s' "$payload" \
  | jq -c --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '. + {ts: $ts}' \
  >> "$log" 2>/dev/null || :
exit 0
