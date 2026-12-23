#!/usr/bin/env bash
# Claude Code PreToolUse guard for Bash. Wired up in ~/.claude/settings.json.
#   --no-verify   -> deny (never skip the repo's pre-commit / pre-push hooks)
#   gh pr create  -> ask  (PRs get opened on request, not incidentally)
set -u

command -v jq >/dev/null 2>&1 || exit 0

cmd=$(jq -r '.tool_input.command // empty')
[ -n "$cmd" ] || exit 0

decide() {
  reason=$(printf '%s' "$2" | jq -Rs .)
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"%s","permissionDecisionReason":%s}}' "$1" "$reason"
  exit 0
}

case "$cmd" in
*--no-verify*)
  decide deny "--no-verify skips the repo's pre-commit and pre-push hooks. Fix whatever they report instead of bypassing them."
  ;;
esac

if printf '%s' "$cmd" | grep -qE '\bgh[[:space:]]+pr[[:space:]]+create\b'; then
  decide ask "Opening a PR is a deliberate step. Confirm this was actually requested before continuing."
fi

exit 0
