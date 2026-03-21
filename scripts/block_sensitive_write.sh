#!/usr/bin/env bash
# block_sensitive_write.sh — PreToolUse hook for Write/Edit/MultiEdit
# Blocks direct writes to sensitive files (.env, credentials, secrets)
# Exit code 2 = block the operation

set -uo pipefail

INPUT=$(cat)

# Verify jq is functional
if ! printf '{}' | jq '.' &>/dev/null; then
    echo '{"hookSpecificOutput": {"permissionDecision": "deny", "reason": "Snyder requires jq to inspect file operations. Install jq."}}'
    exit 2
fi

FILE_PATH=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.filePath // .tool_input.notebook_path // .tool_input.notebookPath // empty' 2>/dev/null)

if [[ -z "$FILE_PATH" ]]; then
    exit 0
fi

# Extract the basename for matching
BASENAME=$(basename "$FILE_PATH")

# P4-004: Lowercase for case-insensitive filesystem matching (macOS APFS)
BASENAME_LOWER=$(printf '%s' "$BASENAME" | tr '[:upper:]' '[:lower:]')

DENIED=""

# P4-003 (hooks): Allow .env.example/.env.sample/.env.template (documentation files)
case "$BASENAME_LOWER" in
    .env.example|.env.sample|.env.template)
        exit 0
        ;;
esac

# Check against sensitive file patterns (case-insensitive via lowercased basename)
case "$BASENAME_LOWER" in
    .env|.env.*)
        DENIED="Direct write to $BASENAME. Snyder says: Hands off the environment files. Those are above your pay grade."
        ;;
    # P15-S04: Match credentials/secrets anywhere in basename (synced with block_dangerous.sh)
    *credentials|*credentials.*)
        DENIED="Direct write to $BASENAME. Snyder says: Credentials files are not something you casually overwrite."
        ;;
    *secrets|*secrets.*|*.secret)
        DENIED="Direct write to $BASENAME. Snyder says: The secrets file is called that for a reason. Denied."
        ;;
    id_rsa|id_ed25519|id_ecdsa|*.pem|*.key|*.keystore|*.jks|*.p12|authorized_keys|master.key)
        DENIED="Direct write to $BASENAME. Snyder says: Writing to private key files? I don't think so."
        ;;
esac

if [[ -n "$DENIED" ]]; then
    REASON_ESCAPED=$(printf '%s\n' "$DENIED" | jq -Rs .)
    echo "{\"hookSpecificOutput\": {\"permissionDecision\": \"deny\", \"reason\": ${REASON_ESCAPED}}}"
    exit 2
fi

exit 0
