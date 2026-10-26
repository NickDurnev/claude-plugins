# Sourced, not executed. POSIX sh; bash 3.2 compatible.
#
# Claude Code injects a rule that carries a `paths:` glob only when a matching
# file passes through the Read, Edit or Write tool. A command that reads with
# `cat` or writes with `sed -i` touches the same file and gets nothing
# (anthropics/claude-code#88565). These helpers reproduce the matcher so the
# PostToolUse hook can deliver what the harness skipped.

HRR_MAX_INJECT_CHARS=24000   # one tool call must not flood the context
HRR_MAX_RULES_PER_CALL=6

hrr_have() { command -v "$1" >/dev/null 2>&1; }

hrr_json_get() { jq -r --arg k "$1" '.[$k] // empty' 2>/dev/null; }

# Per-session scratch. Mirrors herdr-hunk-review: prefer the harness-provided
# data dir, fall back to a stable home path so a session started outside the
# hook context still finds its own ledger. Never guesses a third location.
hrr_state_dir() {
  session=$1
  [ -n "$session" ] || return 1
  root=${CLAUDE_PLUGIN_DATA:-}
  [ -n "$root" ] || root="$HOME/.claude/herdr-rule-reach"
  dir="$root/sessions/$(printf '%s' "$session" | tr -cd 'A-Za-z0-9_-')"
  mkdir -p "$dir" 2>/dev/null || return 1
  printf '%s' "$dir"
}

# The directory whose `.claude/rules` governs this command. Claude Code resolves
# project rules from the project root, so walk up rather than assuming cwd is it.
hrr_project_root() {
  d=$1
  [ -n "$d" ] || return 1
  while [ "$d" != "/" ] && [ -n "$d" ]; do
    if [ -d "$d/.claude/rules" ]; then printf '%s' "$d"; return 0; fi
    d=$(dirname "$d")
  done
  return 1
}

# Collapse `.`, `..` and repeated slashes without realpath, which is not present
# on every macOS this has to run on.
hrr_normalize() {
  printf '%s' "$1" | awk '{
    n = split($0, part, "/"); out = ""
    for (i = 1; i <= n; i++) {
      p = part[i]
      if (p == "" || p == ".") continue
      if (p == "..") { sub(/\/[^\/]*$/, "", out); continue }
      out = out "/" p
    }
    if (out == "") out = "/"
    print out
  }'
}

# A glob as picomatch reads it, rendered as an ERE anchored end to end.
#   **/   any number of leading directories, or none
#   **    anything, slashes included
#   *     anything but a slash
hrr_glob_ere() {
  printf '%s' "$1" | awk '{
    s = $0; out = ""; i = 1; n = length(s)
    while (i <= n) {
      c = substr(s, i, 1)
      if (substr(s, i, 3) == "**/") { out = out "(.*/)?"; i += 3; continue }
      if (substr(s, i, 2) == "**")  { out = out ".*";     i += 2; continue }
      if (c == "*") { out = out "[^/]*"; i++; continue }
      if (c == "?") { out = out "[^/]";  i++; continue }
      if (index(".^$+(){}[]|\\", c) > 0) { out = out "\\" c; i++; continue }
      out = out c; i++
    }
    print "^" out "$"
  }'
}

# The globs a rule declares, one per line. Accepts both frontmatter forms:
# a YAML list, and the inline `paths: a/**, b/**` that issue #16853 used.
hrr_rule_globs() {
  awk '
    NR == 1 && $0 != "---" { exit }
    NR == 1 { inside = 1; next }
    inside && $0 == "---" { exit }
    inside && /^paths:/ {
      line = $0; sub(/^paths:[[:space:]]*/, "", line)
      if (line != "") { n = split(line, g, /[[:space:]]*,[[:space:]]*/)
                        for (i = 1; i <= n; i++) print g[i]; next }
      listing = 1; next
    }
    inside && listing && /^[[:space:]]*-[[:space:]]*/ {
      v = $0; sub(/^[[:space:]]*-[[:space:]]*/, "", v); print v; next
    }
    inside && listing && /^[A-Za-z]/ { listing = 0 }
  ' "$1" | sed 's/^["'\'']//; s/["'\'']$//' | sed 's/[[:space:]]*$//' | grep -v '^$'
}

# Everything after the closing `---`. The harness strips frontmatter before it
# shows a rule to the model, so this matches what a native injection looks like.
hrr_rule_body() {
  awk '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm == 1 && $0 == "---" { fm = 2; next }
    fm == 1 { next }
    { print }
  ' "$1"
}

# Path-like tokens in a shell command, made relative to the project root.
# Deliberately generous: a token that is not a real path simply matches no glob.
hrr_command_paths() {
  cmd=$1; cwd=$2; root=$3
  printf '%s' "$cmd" \
    | tr -c 'A-Za-z0-9_./@+-' '\n' \
    | grep -E '[./]' \
    | sort -u \
    | while IFS= read -r tok; do
        [ -n "$tok" ] || continue
        case $tok in
          /*) abs=$tok ;;
           *) abs="$cwd/$tok" ;;
        esac
        abs=$(hrr_normalize "$abs")
        case $abs in
          "$root"/*) printf '%s\n' "${abs#"$root"/}" ;;
        esac
      done | sort -u
}

# Every glob a rule declares, joined into one anchored ERE. One alternation
# means one grep, which keeps the match out of a pipeline subshell where its
# exit status would be lost.
hrr_rule_ere() {
  hrr_rule_globs "$1" | while IFS= read -r g; do
    [ -n "$g" ] || continue
    hrr_glob_ere "$g"
  done | awk '{ if (NR > 1) printf "|"; printf "%s", $0 } END { if (NR) print "" }'
}

# The instructions log is the instrument, so it must outlive the session that
# wrote it. The ledger is scratch and dies with the session; this does not.
hrr_log_file() {
  session=$(printf '%s' "$1" | tr -cd 'A-Za-z0-9_-')
  [ -n "$session" ] || return 1
  root=${CLAUDE_PLUGIN_DATA:-}
  [ -n "$root" ] || root="$HOME/.claude/herdr-rule-reach"
  mkdir -p "$root/logs" 2>/dev/null || return 1
  printf '%s/logs/%s.jsonl' "$root" "$session"
}
