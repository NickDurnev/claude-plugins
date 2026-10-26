#!/bin/sh
# SessionEnd: drop this session's scratch.
#
# Only the ledger goes. The instructions log is evidence - deleting it at
# SessionEnd would destroy the record exactly when it becomes readable - so it
# lives under logs/ and is swept on age instead.
set -ef
. "$(dirname "$0")/common.sh"
payload=$(cat)
hrr_have jq || exit 0
session=$(printf '%s' "$payload" | hrr_json_get session_id)
root=${CLAUDE_PLUGIN_DATA:-$HOME/.claude/herdr-rule-reach}

# A crashed session leaves its ledger behind; sweep so the root cannot grow
# without limit. Logs are kept far longer, being the thing worth reading.
[ -d "$root/sessions" ] && find "$root/sessions" -maxdepth 1 -mindepth 1 -type d -mtime +7 -exec rm -rf {} + 2>/dev/null || :
[ -d "$root/logs" ] && find "$root/logs" -maxdepth 1 -type f -name '*.jsonl' -mtime +30 -delete 2>/dev/null || :

if [ -n "$session" ]; then
  dir=$(hrr_state_dir "$session" 2>/dev/null) && rm -rf "$dir" 2>/dev/null || :
fi
exit 0
