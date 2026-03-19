#!/usr/bin/env bash
# block_dangerous.sh — PreToolUse hook to block dangerous bash commands
# Reads tool_input JSON from stdin, inspects the command
# Outputs JSON with permissionDecision: "deny" if dangerous
# Exit code 2 = block the command

set -uo pipefail

INPUT=$(cat)
COMMAND=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

if [[ -z "$COMMAND" ]]; then
    exit 0
fi

DENIED=""

# --- Force push (but allow --force-with-lease which is the safe alternative) ---
# BH-009: Catch combined short flags like -fu, -uf
# P2-007: Block when both --force and --force-with-lease are present (--force wins in git)
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+push\s+.*--force|git\s+push\s+.*-[a-zA-Z]*f'; then
    # Only allow if --force-with-lease is present AND standalone --force is NOT
    if printf '%s\n' "$COMMAND" | grep -qE '\-\-force-with-lease' && ! printf '%s\n' "$COMMAND" | grep -qE '\-\-force(\s|$)'; then
        : # Safe: --force-with-lease without --force
    else
        DENIED="git push --force. Snyder says: Force push is how history gets rewritten. I don't allow it."
    fi
fi

# --- Broad recursive deletes ---
# BH-010: Catch separate flags (rm -r -f /) and long-form (rm --recursive --force /)
if printf '%s\n' "$COMMAND" | grep -qE 'rm\s+(-[a-z]*r[a-z]*f|-[a-z]*f[a-z]*r)[a-z]*\s+(/(\s|$|\*)|\*(\s|$)|\.(\s|$)|~(\s|$))'; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND" | grep -qE 'rm\s+(-r\s+-f|-f\s+-r)\s+(/(\s|$|\*)|\*(\s|$)|\.(\s|$)|~(\s|$))'; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND" | grep -qE 'rm\s+--recursive\s+--force\s+(/(\s|$|\*)|\*(\s|$)|\.(\s|$)|~(\s|$))'; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND" | grep -qE 'rm\s+--force\s+--recursive\s+(/(\s|$|\*)|\*(\s|$)|\.(\s|$)|~(\s|$))'; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
fi

# --- Curl pipe to bash ---
# BH-012: Catch sudo before shell
if printf '%s\n' "$COMMAND" | grep -qE 'curl\s.*\|\s*(sudo\s+)?(ba)?sh|wget\s.*\|\s*(sudo\s+)?(ba)?sh'; then
    DENIED="Piping remote content to shell. Snyder says: Running untrusted code from the internet? What are you, a junior dev in 2015?"
fi

# --- chmod 777 ---
if printf '%s\n' "$COMMAND" | grep -qE 'chmod\s+(-R\s+)?777'; then
    DENIED="chmod 777. Snyder says: World-writable permissions. Might as well leave the front door open with a sign that says 'rob me'."
fi

# --- Writing to sensitive files ---
if printf '%s\n' "$COMMAND" | grep -qE '>\s*\.env\b|>\s*\.env\.|>\s*credentials|>\s*secrets\.'; then
    DENIED="Writing to sensitive file. Snyder says: Hands off the secrets files. Those are above your pay grade."
fi

# --- git reset --hard ---
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+reset\s+--hard'; then
    DENIED="git reset --hard. Snyder says: Destroying uncommitted work without asking? Not on my watch."
fi

# --- Drop database ---
if printf '%s\n' "$COMMAND" | grep -qiE 'drop\s+(database|table|schema)\b'; then
    DENIED="DROP DATABASE/TABLE/SCHEMA. Snyder says: Dropping production data? I don't think so, pal."
fi

if [[ -n "$DENIED" ]]; then
    # Output JSON for hook system
    REASON_ESCAPED=$(echo "$DENIED" | jq -Rs .)
    echo "{\"hookSpecificOutput\": {\"permissionDecision\": \"deny\", \"reason\": ${REASON_ESCAPED}}}"
    exit 2
fi

exit 0
