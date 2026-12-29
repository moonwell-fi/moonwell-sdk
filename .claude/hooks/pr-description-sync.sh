#!/bin/bash
set -euo pipefail

input="$(cat)"
command="$(echo "$input" | jq -r '.tool_input.command // empty')"

if [[ "$command" != *"git push"* ]]; then
  exit 0
fi

pr_url="$(gh pr view --json url -q '.url' 2>/dev/null || true)"

if [[ -n "$pr_url" ]]; then
  echo "$pr_url" | jq -R '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: ("This branch has an open PR (" + . + "). Its description needs an update if the pushed changes altered the scope or the test plan.")}}'
fi

exit 0
