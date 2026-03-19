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

DENIED=""

# Check against sensitive file patterns
case "$BASENAME" in
    .env|.env.*|.env.local|.env.production|.env.staging)
        DENIED="Direct write to $BASENAME. Snyder says: Hands off the environment files. Those are above your pay grade."
        ;;
    credentials|credentials.*|.credentials)
        DENIED="Direct write to $BASENAME. Snyder says: Credentials files are not something you casually overwrite."
        ;;
    secrets.*|.secrets|*.secret)
        DENIED="Direct write to $BASENAME. Snyder says: The secrets file is called that for a reason. Denied."
        ;;
    id_rsa|id_ed25519|id_ecdsa|*.pem|*.key)
        DENIED="Direct write to $BASENAME. Snyder says: Writing to private key files? I don't think so."
        ;;
esac

if [[ -n "$DENIED" ]]; then
    REASON_ESCAPED=$(printf '%s\n' "$DENIED" | jq -Rs .)
    echo "{\"hookSpecificOutput\": {\"permissionDecision\": \"deny\", \"reason\": ${REASON_ESCAPED}}}"
    exit 2
fi

exit 0
