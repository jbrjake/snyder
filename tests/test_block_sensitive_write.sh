#!/usr/bin/env bash
# Tests for scripts/block_sensitive_write.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/block_sensitive_write.sh"

echo "=== block_sensitive_write.sh ==="

# Helper: pipe JSON file_path to the script
run_write() {
    local path="$1"
    echo "{\"tool_input\": {\"file_path\": \"$path\"}}" | "$SCRIPT"
}

run_write_exit() {
    local path="$1"
    echo "{\"tool_input\": {\"file_path\": \"$path\"}}" | "$SCRIPT" > /dev/null 2>&1
    echo $?
}

# --- Should BLOCK (exit 2) ---

echo ""
echo "Should block:"

EXIT=$(run_write_exit ".env")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .env"; else fail "blocks write to .env" "exit $EXIT"; fi

EXIT=$(run_write_exit "/home/user/project/.env")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to /path/.env"; else fail "blocks write to /path/.env" "exit $EXIT"; fi

EXIT=$(run_write_exit ".env.local")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .env.local"; else fail "blocks write to .env.local" "exit $EXIT"; fi

EXIT=$(run_write_exit ".env.production")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .env.production"; else fail "blocks write to .env.production" "exit $EXIT"; fi

EXIT=$(run_write_exit "credentials")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to credentials"; else fail "blocks write to credentials" "exit $EXIT"; fi

# P8-F2: .credentials.* (hidden credentials files with extensions)
EXIT=$(run_write_exit ".credentials.json")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .credentials.json"; else fail "blocks write to .credentials.json" "exit $EXIT"; fi

EXIT=$(run_write_exit ".credentials.yml")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .credentials.yml"; else fail "blocks write to .credentials.yml" "exit $EXIT"; fi

EXIT=$(run_write_exit "/etc/secrets.yml")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to secrets.yml"; else fail "blocks write to secrets.yml" "exit $EXIT"; fi

# P7-008: .secrets.yml/.secrets.json (hidden secrets files with extensions)
EXIT=$(run_write_exit ".secrets.yml")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .secrets.yml"; else fail "blocks write to .secrets.yml" "exit $EXIT"; fi

EXIT=$(run_write_exit ".secrets.json")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .secrets.json"; else fail "blocks write to .secrets.json" "exit $EXIT"; fi

EXIT=$(run_write_exit "app.secret")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to app.secret"; else fail "blocks write to app.secret" "exit $EXIT"; fi

# P15-S04: Wider patterns — match credentials/secrets anywhere in basename
EXIT=$(run_write_exit "db_credentials")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to db_credentials"; else fail "blocks write to db_credentials" "exit $EXIT"; fi

EXIT=$(run_write_exit "client_secrets.json")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to client_secrets.json"; else fail "blocks write to client_secrets.json" "exit $EXIT"; fi

EXIT=$(run_write_exit "vault_secrets.yml")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to vault_secrets.yml"; else fail "blocks write to vault_secrets.yml" "exit $EXIT"; fi

EXIT=$(run_write_exit "id_rsa")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to id_rsa"; else fail "blocks write to id_rsa" "exit $EXIT"; fi

EXIT=$(run_write_exit "/home/user/.ssh/id_ed25519")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to id_ed25519"; else fail "blocks write to id_ed25519" "exit $EXIT"; fi

EXIT=$(run_write_exit "server.key")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .key file"; else fail "blocks write to .key file" "exit $EXIT"; fi

EXIT=$(run_write_exit "cert.pem")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .pem file"; else fail "blocks write to .pem file" "exit $EXIT"; fi

# --- Should ALLOW (exit 0) ---

echo ""
echo "Should allow:"

EXIT=$(run_write_exit "src/main.py")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to main.py"; else fail "allows write to main.py" "exit $EXIT"; fi

EXIT=$(run_write_exit "config.yml")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to config.yml"; else fail "allows write to config.yml" "exit $EXIT"; fi

EXIT=$(run_write_exit ".gitignore")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to .gitignore"; else fail "allows write to .gitignore" "exit $EXIT"; fi

EXIT=$(run_write_exit "README.md")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to README.md"; else fail "allows write to README.md" "exit $EXIT"; fi

EXIT=$(run_write_exit "environment.ts")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to environment.ts (not .env)"; else fail "allows write to environment.ts" "exit $EXIT"; fi

# --- Edge cases ---

echo ""
echo "Edge cases:"

EXIT=$(echo '{}' | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 0 ]]; then pass "empty JSON exits 0"; else fail "empty JSON exits 0" "exit $EXIT"; fi

EXIT=$(echo '' | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 0 ]]; then pass "empty input exits 0"; else fail "empty input exits 0" "exit $EXIT"; fi

# --- Output format ---

echo ""
echo "Output format:"

OUTPUT=$(run_write ".env")
echo "$OUTPUT" | assert_valid_json "deny output is valid JSON"
echo "$OUTPUT" | assert_contains "has permissionDecision" "permissionDecision"
echo "$OUTPUT" | assert_contains "has deny value" "deny"

# --- P4-004: Case-insensitive filesystem bypass ---

echo ""
echo "Case-insensitive bypass (P4-004):"

EXIT=$(run_write_exit ".ENV")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to .ENV (uppercase)"; else fail "blocks write to .ENV" "exit $EXIT"; fi

EXIT=$(run_write_exit "CREDENTIALS")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to CREDENTIALS (uppercase)"; else fail "blocks write to CREDENTIALS" "exit $EXIT"; fi

EXIT=$(run_write_exit "Id_Rsa")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to Id_Rsa (mixed case)"; else fail "blocks write to Id_Rsa" "exit $EXIT"; fi

# --- P4-003: .env.example should be allowed ---

echo ""
echo "Template files (P4-003):"

EXIT=$(run_write_exit ".env.example")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to .env.example"; else fail "allows write to .env.example" "exit $EXIT"; fi

EXIT=$(run_write_exit ".env.sample")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to .env.sample"; else fail "allows write to .env.sample" "exit $EXIT"; fi

EXIT=$(run_write_exit ".env.template")
if [[ "$EXIT" -eq 0 ]]; then pass "allows write to .env.template"; else fail "allows write to .env.template" "exit $EXIT"; fi

# --- P4-006: Key file sync ---

echo ""
echo "Key file protection (P4-006):"

EXIT=$(run_write_exit "authorized_keys")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to authorized_keys"; else fail "blocks write to authorized_keys" "exit $EXIT"; fi

EXIT=$(run_write_exit "master.key")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to master.key"; else fail "blocks write to master.key" "exit $EXIT"; fi

EXIT=$(run_write_exit "app.keystore")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to app.keystore"; else fail "blocks write to app.keystore" "exit $EXIT"; fi

# --- P4-029: jq fail-closed test ---

echo ""
echo "jq fail-closed (P4-029):"

JQ_REAL=$(command -v jq 2>/dev/null)
if [[ -n "$JQ_REAL" ]]; then
    TMPBIN=$(mktemp -d)
    printf '#!/bin/sh\nexit 1\n' > "$TMPBIN/jq"
    chmod +x "$TMPBIN/jq"
    JQ_DIR=$(dirname "$JQ_REAL")
    NOJQ_PATH="$TMPBIN:$(printf '%s\n' "$PATH" | tr ':' '\n' | grep -v "^${JQ_DIR}$" | tr '\n' ':')"
    EXIT=$(echo '{"tool_input":{"file_path":"src/main.py"}}' | env PATH="$NOJQ_PATH" bash "$SCRIPT" >/dev/null 2>/dev/null; echo $?)
    if [[ "$EXIT" -eq 2 ]]; then pass "blocks when jq unavailable"; else fail "blocks when jq unavailable" "exit $EXIT"; fi
    rm -rf "$TMPBIN"
fi

# --- Notebook path variant ---

echo ""
echo "Notebook path (P4-011):"

EXIT=$(echo '{"tool_input": {"notebook_path": ".env"}}' | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 2 ]]; then pass "blocks notebook_path to .env"; else fail "blocks notebook_path to .env" "exit $EXIT"; fi

EXIT=$(echo '{"tool_input": {"filePath": "secrets.yml"}}' | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 2 ]]; then pass "blocks filePath (camelCase) to secrets.yml"; else fail "blocks filePath to secrets.yml" "exit $EXIT"; fi

finish
