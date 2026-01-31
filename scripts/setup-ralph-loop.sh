#!/bin/bash

# Ralph Loop Setup Script
# Creates state file for in-session Ralph loop

set -euo pipefail

ALL_ARGS="$*"

# Check for help
if [[ "$ALL_ARGS" == *"--help"* ]] || [[ "$ALL_ARGS" == *"-h"* ]]; then
  cat << 'HELP_EOF'
Ralph Loop - Interactive self-referential development loop

USAGE:
  /ralph-loop [PROMPT...] [OPTIONS]

ARGUMENTS:
  PROMPT...    Initial prompt to start the loop (can be multiple words)

OPTIONS:
  --max-iterations <n>           Maximum iterations before auto-stop (default: unlimited)
  --completion-promise '<text>'  Promise phrase to signal completion
  -h, --help                     Show this help message

DESCRIPTION:
  Starts a Ralph Loop in your CURRENT session. The stop hook prevents
  exit and feeds your output back as input until completion or iteration limit.

  To signal completion, you must output: <promise>YOUR_PHRASE</promise>

EXAMPLES:
  /ralph-loop Build a todo API --completion-promise DONE --max-iterations 20
  /ralph-loop --max-iterations 10 Fix the auth bug
  /ralph-loop Refactor cache layer  (runs forever)

STOPPING:
  Only by reaching --max-iterations or detecting --completion-promise
  No manual stop - Ralph runs infinitely by default!

MONITORING:
  # View current iteration:
  grep '^iteration:' .claude/ralph-loop.local.md

  # View full state:
  head -10 .claude/ralph-loop.local.md
HELP_EOF
  exit 0
fi

# Extract --max-iterations value using regex
MAX_ITERATIONS=0
if [[ "$ALL_ARGS" =~ --max-iterations[[:space:]]+([0-9]+) ]]; then
  MAX_ITERATIONS="${BASH_REMATCH[1]}"
fi

# Extract --completion-promise value
COMPLETION_PROMISE="null"
if [[ "$ALL_ARGS" =~ --completion-promise[[:space:]]+\"([^\"]+)\" ]]; then
  COMPLETION_PROMISE="${BASH_REMATCH[1]}"
elif [[ "$ALL_ARGS" =~ --completion-promise[[:space:]]+\'([^\']+)\' ]]; then
  COMPLETION_PROMISE="${BASH_REMATCH[1]}"
elif [[ "$ALL_ARGS" =~ --completion-promise[[:space:]]+([^[:space:]-][^[:space:]]*([[:space:]]+[^-][^[:space:]]*)*) ]]; then
  COMPLETION_PROMISE="${BASH_REMATCH[1]}"
  COMPLETION_PROMISE=$(echo "$COMPLETION_PROMISE" | sed 's/[[:space:]]*--.*$//')
fi

# Remove options to get the prompt
PROMPT="$ALL_ARGS"
PROMPT=$(echo "$PROMPT" | sed -E 's/--max-iterations[[:space:]]+[0-9]+//g')
PROMPT=$(echo "$PROMPT" | sed -E 's/--completion-promise[[:space:]]+"[^"]*"//g')
PROMPT=$(echo "$PROMPT" | sed -E "s/--completion-promise[[:space:]]+'[^']*'//g")
if [[ "$COMPLETION_PROMISE" != "null" ]]; then
  PROMPT=$(echo "$PROMPT" | sed "s/--completion-promise[[:space:]]*${COMPLETION_PROMISE}//g")
fi
PROMPT=$(echo "$PROMPT" | sed -E 's/--[a-z-]+//g')
PROMPT=$(echo "$PROMPT" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')
PROMPT=$(echo "$PROMPT" | sed -E 's/[[:space:]]+/ /g')

# Validate prompt
if [[ -z "$PROMPT" ]]; then
  echo "❌ Error: No prompt provided" >&2
  echo "   Examples:" >&2
  echo "     /ralph-loop Build a REST API --max-iterations 10" >&2
  echo "     /ralph-loop Fix the bug --completion-promise DONE" >&2
  exit 1
fi

# Create state file
mkdir -p .claude

if [[ -n "$COMPLETION_PROMISE" ]] && [[ "$COMPLETION_PROMISE" != "null" ]]; then
  COMPLETION_PROMISE_YAML="\"$COMPLETION_PROMISE\""
else
  COMPLETION_PROMISE_YAML="null"
fi

SESSION_ID="${CLAUDE_SESSION_ID:-unknown}"

cat > .claude/ralph-loop.local.md <<EOF
---
active: true
iteration: 1
max_iterations: $MAX_ITERATIONS
completion_promise: $COMPLETION_PROMISE_YAML
session_id: "$SESSION_ID"
started_at: "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
---

$PROMPT
EOF

# Output setup message
cat <<EOF
🔄 Ralph loop activated!

Iteration: 1
Max iterations: $(if [[ $MAX_ITERATIONS -gt 0 ]]; then echo $MAX_ITERATIONS; else echo "unlimited"; fi)
Completion promise: $(if [[ "$COMPLETION_PROMISE" != "null" ]]; then echo "$COMPLETION_PROMISE"; else echo "none"; fi)

⚠️  Loop runs until max-iterations or completion-promise is detected!

EOF

echo "$PROMPT"

if [[ "$COMPLETION_PROMISE" != "null" ]]; then
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "To complete: output <promise>$COMPLETION_PROMISE</promise>"
  echo "ONLY when the statement is TRUE. Do not lie to exit!"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
fi
