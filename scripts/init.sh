#!/bin/sh
# SessionStart: start the session with an empty ledger.
#
# A rule is delivered once per session, the way a native injection behaves. The
# ledger is what enforces that, so a resumed or compacted session must not
# inherit the previous one's.
set -e
. "$(dirname "$0")/common.sh"
payload=$(cat)
hrr_have jq || exit 0
session=$(printf '%s' "$payload" | hrr_json_get session_id)
[ -n "$session" ] || exit 0
dir=$(hrr_state_dir "$session") || exit 0
: > "$dir/injected"
exit 0
