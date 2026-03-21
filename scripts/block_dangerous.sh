#!/usr/bin/env bash
# block_dangerous.sh — PreToolUse hook to block dangerous bash commands
# Reads tool_input JSON from stdin, inspects the command
# Outputs JSON with permissionDecision: "deny" if dangerous
# Exit code 2 = block the command

set -uo pipefail

INPUT=$(cat)

# P3-001: Verify jq is functional — fail closed if missing or broken
if ! printf '{}' | jq '.' &>/dev/null; then
    echo '{"hookSpecificOutput": {"permissionDecision": "deny", "reason": "Snyder requires jq to inspect commands. Install jq or all bets are off."}}'
    exit 2
fi

COMMAND=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

if [[ -z "$COMMAND" ]]; then
    exit 0
fi

# P4-005: Collapse multiline commands to single line before matching.
# Claude's Bash tool can send commands with \n which jq decodes to real newlines.
# Line-by-line grep would miss "rm\n-rf /" split across lines.
COMMAND=$(printf '%s' "$COMMAND" | tr '\n' ' ')

# P3-002: Strip shell quotes for rm/sensitive-file target matching
# Catches rm -rf "/", rm -rf '~', echo x > "/path/.env", etc.
COMMAND_UNQUOTED=$(printf '%s\n' "$COMMAND" | tr -d "\"'")

DENIED=""

# --- Force push (but allow --force-with-lease which is the safe alternative) ---
# BH-009: Catch combined short flags like -fu, -uf
# P2-007: Block when both --force and --force-with-lease are present (--force wins in git)
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+push\s+.*--force|git\s+push\s+.*-[a-zA-Z]*f'; then
    # Only allow if --force-with-lease is present AND standalone --force is NOT
    # P7-007: Also allow --force-if-includes (safe safety check, like --force-with-lease)
    # P15-S01: Also check for short -f (including combined like -uf) which overrides lease
    if printf '%s\n' "$COMMAND" | grep -qE '\-\-force-(with-lease|if-includes)' && \
       ! printf '%s\n' "$COMMAND" | grep -qE '\-\-force(\s|$)' && \
       ! printf '%s\n' "$COMMAND" | grep -qE '\s-[a-zA-Z]*f[a-zA-Z]*(\s|$)'; then
        : # Safe: --force-with-lease or --force-if-includes without --force
    else
        DENIED="git push --force. Snyder says: Force push is how history gets rewritten. I don't allow it."
    fi
fi

# P18-S01: git push with + refspec prefix (force push without --force flag)
# P19-001: Use (\S+\s+)+ to handle flags between push and refspec (e.g., git push -u origin +main)
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+push\s+(\S+\s+)+\+'; then
    DENIED="git push with + refspec (force push). Snyder says: Nice try with the refspec trick. I read the man pages too."
fi

# --- Broad recursive deletes ---
# BH-010: Catch separate flags (rm -r -f /) and long-form (rm --recursive --force /)
# P2-008: Also catch path traversal (../..) as a dangerous target
# Dangerous targets: /, /*, ., .., ../.., ~, *
# P3-002: Use quote-stripped command for rm target matching
_RM_TARGETS='(/(\s|$|\*)|\*(\s|$)|\.\.(/\.\.)*(\s|$)|\.(\s|$)|~(\s|$))'
# P8-001: Case-insensitive flag matching — rm -Rf is POSIX canonical on macOS
# P18-002: Allow optional preceding flags (-v, --verbose, etc.) before dangerous flags
_RM_PRE='(-\S+\s+)*'
if printf '%s\n' "$COMMAND_UNQUOTED" | grep -qE "rm\s+${_RM_PRE}(-[a-zA-Z]*[rR][a-zA-Z]*[fF]|-[a-zA-Z]*[fF][a-zA-Z]*[rR])[a-zA-Z]*\s+${_RM_TARGETS}"; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "rm\s+${_RM_PRE}(-r\s+-f|-f\s+-r)\s+${_RM_TARGETS}"; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qE "rm\s+${_RM_PRE}--recursive\s+--force\s+${_RM_TARGETS}"; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qE "rm\s+${_RM_PRE}--force\s+--recursive\s+${_RM_TARGETS}"; then
    DENIED="Broad recursive delete. Snyder says: I've seen careers end this way. Denied."
fi

# P2-009: --no-preserve-root is always dangerous with recursive force
if printf '%s\n' "$COMMAND" | grep -qE 'rm\s.*--no-preserve-root'; then
    DENIED="rm --no-preserve-root. Snyder says: You disabled the safety catch on purpose. That tells me everything I need to know. Denied."
fi

# --- Curl/wget pipe to shell ---
# BH-012: Catch sudo before shell
# P3-007: Catch zsh, python, perl, ruby, node as pipe targets + download-then-execute
# P8-003: sudo applies to ALL interpreters, not just sh variants
_SHELL_PAT='(sudo\s+)?((ba|z|da|fi|c|k)?sh|python[23]?|perl|ruby|node)'
# R2-001: download-then-execute with same interpreter set
# P7-006: Include source and . (dot-source) as execution methods
# P8-003: Include sudo for download-then-execute
# P11-S04: Add exec and eval as execution methods
_EXEC_PAT='(sudo\s+)?((ba|z|da|fi|c|k)?sh|python[23]?|perl|ruby|node|source|\.|exec|eval)\s'
if printf '%s\n' "$COMMAND" | grep -qE "curl\s.*\|\s*(${_SHELL_PAT})|wget\s.*\|\s*(${_SHELL_PAT})"; then
    DENIED="Piping remote content to shell. Snyder says: Running untrusted code from the internet? What are you, a junior dev in 2015?"
# P7-005: Check && and ; separators between download and execute
# P8-006: Match long-form --output/--output-document as well as -o/-O
# P11-S01: wget -O needs \s+ after -O (space between flag and filename)
elif printf '%s\n' "$COMMAND" | grep -qE "curl\s.*(-o|--output)\s+\S+.*(&&|;)\s*${_EXEC_PAT}|wget\s.*(-O\s+|--output-document(=|\s+))\S+.*(&&|;)\s*${_EXEC_PAT}"; then
    DENIED="Download-then-execute. Snyder says: Downloading and running in one command? I see what you're doing. Denied."
# P18-S02: curl > file && exec (shell redirect variant)
elif printf '%s\n' "$COMMAND" | grep -qE "curl\s.*>\s*\S+.*(&&|;)\s*${_EXEC_PAT}"; then
    DENIED="Download-then-execute. Snyder says: Redirecting curl output and executing it? Same trick, different syntax. Denied."
# P18-S03: wget without -O && exec (saves to default filename)
elif printf '%s\n' "$COMMAND" | grep -qE "wget\s+\S+.*(&&|;)\s*${_EXEC_PAT}"; then
    DENIED="Download-then-execute. Snyder says: wget and execute. I see you. Denied."
# P18-S04: base64 decode piped to shell (obfuscation bypass)
elif printf '%s\n' "$COMMAND" | grep -qE "base64\s+(-d|--decode).*\|\s*(${_SHELL_PAT})"; then
    DENIED="Encoded content piped to shell. Snyder says: Base64 obfuscation to hide malicious commands? I'm not that easy to fool."
fi

# --- chmod 777 ---
# P7-002: Match octal prefix 0777 as well as 777
# P11-S03: Match any number of leading zeros (00777, 000777, etc.)
# P18-S05: Match symbolic modes a+rwx, ugo+rwx, a=rwx
if printf '%s\n' "$COMMAND" | grep -qE 'chmod\s+(-R\s+)?0*777'; then
    DENIED="chmod 777. Snyder says: World-writable permissions. Might as well leave the front door open with a sign that says 'rob me'."
elif printf '%s\n' "$COMMAND" | grep -qE 'chmod\s+(-R\s+)?(a\+rwx|ugo\+rwx|a=rwx)'; then
    DENIED="chmod world-writable. Snyder says: Symbolic mode, same result. World-writable permissions. Denied."
fi

# P18-S06: find -delete on dangerous targets (/ and ~ only — . is normal for find)
_FIND_DANGEROUS='(/(\s|$)|\*(\s|$)|~(\s|$))'
if printf '%s\n' "$COMMAND_UNQUOTED" | grep -qE "find\s+${_FIND_DANGEROUS}.*-delete"; then
    DENIED="find -delete on broad target. Snyder says: find -delete is rm -rf's quieter cousin. Still denied."
fi

# --- Writing to sensitive files ---
# P2-010: Catch cp, mv, tee targeting sensitive files, not just shell redirects
# P3-004: Match .env with path prefixes (e.g., /home/user/.env, ./dir/.env)
# P3-013: Catch sed -i targeting sensitive files
# P4-006: Sync with block_sensitive_write.sh — include key files, case-insensitive
# P7-003: Add .jks/.p12 (synced with block_sensitive_write.sh)
# P7-004: Match bare secrets/.secrets (without requiring a dot after)
_SENSITIVE='(\S*\.env\b|\S*\.env\.|\S*credentials\b|\S*secrets\b|\S*\.secrets\b|\S*\.secret\b|\S*\.pem\b|\S*\.key\b|\S*id_rsa\b|\S*id_ed25519\b|\S*id_ecdsa\b|\S*\.keystore\b|\S*\.jks\b|\S*\.p12\b|\S*authorized_keys\b|\S*master\.key\b)'
# R5-001: Exclude .env.example/.env.sample/.env.template (documentation files)
# P11-S02: Anchor to end — prevent .env.example/ directory in path from bypassing checks
_SENSITIVE_EXCLUDE='\.env\.(example|sample|template)(\s|$)'
# P4-004: Case-insensitive matching for macOS APFS
if printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE ">\s*${_SENSITIVE}" && ! printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE ">\s*\S*${_SENSITIVE_EXCLUDE}"; then
    DENIED="Writing to sensitive file. Snyder says: Hands off the secrets files. Those are above your pay grade."
# P7-001: Per-destination exclude — check the DESTINATION, not the whole command.
# P8-002: Use (\S+\s+)* to consume flags before source/destination args.
# P8-005: tee exclude uses same flag-consuming pattern.
# Block pattern uses (\S+\s+)* (zero+) to catch "cp .env" and "cp -v src .env".
# Exclude pattern uses (\S+\s+)+ (one+) so it can't skip to the source and must
# consume at least one arg+space before checking the exclude target.
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "(cp|mv)\s+(\S+\s+)*${_SENSITIVE}" && \
     ! printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "(cp|mv)\s+(\S+\s+)+\S*${_SENSITIVE_EXCLUDE}"; then
    DENIED="Writing to sensitive file. Snyder says: Hands off the secrets files. Those are above your pay grade."
# P15-S03: tee writes ALL args — strip excluded files, re-check for remaining sensitive targets
# This prevents tee .env .env.example from being allowed (mixed safe/sensitive destinations)
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "tee\s+(\S+\s+)*${_SENSITIVE}"; then
    _TEE_CMD=$(printf '%s\n' "$COMMAND_UNQUOTED" | sed -E 's/[^ ]*\.env\.(example|sample|template)//gi')
    if printf '%s\n' "$_TEE_CMD" | grep -qiE "${_SENSITIVE}"; then
        DENIED="Writing to sensitive file. Snyder says: Hands off the secrets files. Those are above your pay grade."
    fi
# P12-S01: sed -i.bak (BSD backup suffix) and --in-place=.bak bypass — match optional suffix
elif printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "sed\s+(-i\S*|--in-place(=\S*)?)\s+.*${_SENSITIVE}" && \
     ! printf '%s\n' "$COMMAND_UNQUOTED" | grep -qiE "sed\s+(-i\S*|--in-place(=\S*)?)\s+.*\S*${_SENSITIVE_EXCLUDE}"; then
    DENIED="In-place edit of sensitive file. Snyder says: Hands off the secrets files. Those are above your pay grade."
fi

# --- git reset --hard ---
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+reset\s+--hard'; then
    DENIED="git reset --hard. Snyder says: Destroying uncommitted work without asking? Not on my watch."
fi

# --- P3-014: git clean with force flag ---
if printf '%s\n' "$COMMAND" | grep -qE 'git\s+clean\s+.*-[a-zA-Z]*f'; then
    DENIED="git clean -f. Snyder says: Removing all untracked files? That's a one-way trip. Denied."
fi

# --- Drop database ---
# P2-011: Exclude text-processing commands that might mention DROP in data they process
# P3-012: Only exclude when the command has no pipe (piped commands can execute real DROP)
# P3-022: Extended exclusion list includes sed, awk, perl, find, jq, yq
_DROP_SAFE='^(grep|rg|ag|echo|printf|cat|head|tail|less|more|sed|awk|perl|find|jq|yq|python|python3|ruby|node)\s'
if printf '%s\n' "$COMMAND" | grep -qiE 'drop\s+(database|table|schema)\b'; then
    # Only apply the safe-command exclusion if there are no pipes or chains (could reach a DB)
    # P15-S02: Also catch && and ; chains — safe command prefix only validates the first in chain
    if printf '%s\n' "$COMMAND" | grep -qE '\||&&|;'; then
        DENIED="DROP DATABASE/TABLE/SCHEMA. Snyder says: Dropping production data? I don't think so, pal."
    elif ! printf '%s\n' "$COMMAND" | grep -qE "${_DROP_SAFE}"; then
        DENIED="DROP DATABASE/TABLE/SCHEMA. Snyder says: Dropping production data? I don't think so, pal."
    fi
fi

if [[ -n "$DENIED" ]]; then
    # Output JSON for hook system
    REASON_ESCAPED=$(printf '%s\n' "$DENIED" | jq -Rs .)
    echo "{\"hookSpecificOutput\": {\"permissionDecision\": \"deny\", \"reason\": ${REASON_ESCAPED}}}"
    exit 2
fi

exit 0
