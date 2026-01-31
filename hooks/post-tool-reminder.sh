#!/bin/bash

# Ralph Loop PostToolUse Hook
# Reminds Claude to end iterations cleanly (not with tool calls)
# This helps ensure the Stop hook fires correctly

# Quick exit if no ralph-loop active
RALPH_STATE_FILE=".claude/ralph-loop.local.md"
if [[ ! -f "$RALPH_STATE_FILE" ]]; then
  exit 0
fi

# Read hook input
HOOK_INPUT=$(cat)

# Extract tool name
TOOL_NAME=$(echo "$HOOK_INPUT" | jq -r '.tool_name // empty' 2>/dev/null)

# Only remind after "final" type tools
case "$TOOL_NAME" in
  Write|Edit|NotebookEdit)
    ;;
  Bash)
    COMMAND=$(echo "$HOOK_INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)
    if [[ ! "$COMMAND" =~ (\>|tee|mv|cp|rm|mkdir|touch) ]]; then
      exit 0
    fi
    ;;
  *)
    exit 0
    ;;
esac

# Session isolation check
FRONTMATTER=$(sed -n '/^---$/,/^---$/{ /^---$/d; p; }' "$RALPH_STATE_FILE")
STORED_SESSION_ID=$(echo "$FRONTMATTER" | grep '^session_id:' | sed 's/session_id: *//' | sed 's/^"\(.*\)"$/\1/' || true)

CURRENT_SESSION_ID="${CLAUDE_SESSION_ID:-}"
if [[ -z "$CURRENT_SESSION_ID" ]]; then
  CURRENT_SESSION_ID=$(echo "$HOOK_INPUT" | jq -r '.session_id // empty' 2>/dev/null)
fi
if [[ -z "$CURRENT_SESSION_ID" ]]; then
  TRANSCRIPT_PATH=$(echo "$HOOK_INPUT" | jq -r '.transcript_path // empty' 2>/dev/null)
  if [[ -n "$TRANSCRIPT_PATH" ]]; then
    CURRENT_SESSION_ID=$(basename "$TRANSCRIPT_PATH" .jsonl)
  fi
fi

if [[ -n "$STORED_SESSION_ID" ]] && [[ "$STORED_SESSION_ID" != "null" ]] && [[ -n "$CURRENT_SESSION_ID" ]]; then
  if [[ "$STORED_SESSION_ID" != "$CURRENT_SESSION_ID" ]]; then
    exit 0
  fi
fi

# Get current iteration
ITERATION=$(echo "$FRONTMATTER" | grep '^iteration:' | sed 's/iteration: *//')

# Output context reminder
cat << EOF
{
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "additionalContext": "🔄 Ralph Loop iteration $ITERATION active. REMINDER: End this iteration with a STATEMENT (not a question or tool call) to ensure the loop continues correctly."
  }
}
EOF

exit 0
