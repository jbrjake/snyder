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

EXIT=$(run_write_exit "/etc/secrets.yml")
if [[ "$EXIT" -eq 2 ]]; then pass "blocks write to secrets.yml"; else fail "blocks write to secrets.yml" "exit $EXIT"; fi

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

finish
