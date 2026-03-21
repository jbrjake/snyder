#!/usr/bin/env bash
# Tests for scripts/post_bash_format.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/post_bash_format.sh"

echo "=== post_bash_format.sh ==="

# Helper: pipe JSON command to the script
run_post_bash() {
    local cmd="$1"
    echo "{\"tool_input\": {\"command\": \"$cmd\"}}" | "$SCRIPT" 2>&1
}

run_post_bash_exit() {
    local cmd="$1"
    echo "{\"tool_input\": {\"command\": \"$cmd\"}}" | "$SCRIPT" > /dev/null 2>&1
    echo $?
}

# --- Always exits 0 ---

echo ""
echo "Exit codes:"

EXIT=$(run_post_bash_exit "echo hello > /tmp/test.py")
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for redirect to .py"; else fail "exits 0 for redirect to .py" "exit $EXIT"; fi

EXIT=$(run_post_bash_exit "ls -la")
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for non-file command"; else fail "exits 0 for non-file command" "exit $EXIT"; fi

EXIT=$(run_post_bash_exit "echo hello > test.txt")
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for unsupported extension"; else fail "exits 0 for unsupported extension" "exit $EXIT"; fi

EXIT=$(echo '{}' | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for empty input"; else fail "exits 0 for empty input" "exit $EXIT"; fi

# --- Pattern detection ---

echo ""
echo "Pattern detection:"

# Create a real file and verify the script detects the redirect pattern
TEST_PY="$TEST_TMPDIR/target.py"
echo "x=1" > "$TEST_PY"
EXIT=$(echo "{\"tool_input\": {\"command\": \"cat > $TEST_PY\"}}" | "$SCRIPT" > /dev/null 2>&1; echo $?)
if [[ "$EXIT" -eq 0 ]]; then pass "handles redirect to existing .py file"; else fail "handles redirect to existing .py file" "exit $EXIT"; fi

# Non-existent file should exit 0 gracefully
EXIT=$(run_post_bash_exit "echo x > /tmp/nonexistent_dir/test.py")
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for non-existent target"; else fail "exits 0 for non-existent target" "exit $EXIT"; fi

# --- Formatting behavior (if ruff is available) ---

echo ""
echo "Format behavior:"

if command -v ruff &>/dev/null; then
    # Create a badly formatted Python file
    FMT_PY="$TEST_TMPDIR/fmt_test.py"
    printf 'x=1\ny=2\nz  =  3\n' > "$FMT_PY"
    BEFORE=$(cat "$FMT_PY")

    echo "{\"tool_input\": {\"command\": \"cat > $FMT_PY\"}}" | "$SCRIPT" > /dev/null 2>&1
    AFTER=$(cat "$FMT_PY")

    # P4-010: This test must be falsifiable — fail if formatting didn't change
    if [[ "$BEFORE" != "$AFTER" ]]; then
        pass "ruff formats Python file via Bash redirect"
    else
        fail "ruff formats Python file via Bash redirect" "file unchanged after formatting"
    fi
else
    skip "ruff format via Bash" "ruff not installed"
fi

# --- Tee pattern (P4-027) ---

echo ""
echo "Tee pattern:"

# P7-020: Verify tee formatting actually changes file (not just exit 0)
if command -v ruff &>/dev/null; then
    TEE_PY="$TEST_TMPDIR/tee_target.py"
    printf 'x  =   1\ny=2\n' > "$TEE_PY"
    BEFORE=$(cat "$TEE_PY")
    echo "{\"tool_input\": {\"command\": \"echo x | tee $TEE_PY\"}}" | "$SCRIPT" > /dev/null 2>&1
    AFTER=$(cat "$TEE_PY")
    if [[ "$BEFORE" != "$AFTER" ]]; then
        pass "ruff formats Python file via tee pattern"
    else
        fail "ruff formats Python file via tee pattern" "file unchanged"
    fi
else
    skip "tee format test" "ruff not installed"
fi

EXIT=$(run_post_bash_exit "echo x | tee /tmp/nonexistent.go")
if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 for tee to non-existent .go file"; else fail "exits 0 for tee to non-existent .go file" "exit $EXIT"; fi

# P15-Q01: SNYDER_FORMAT_ON_EDIT=false should skip formatting
if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/skip_fmt.py" << 'PYEOF'
x  =   1
PYEOF
    BEFORE=$(cat "$TEST_TMPDIR/skip_fmt.py")
    SNYDER_FORMAT_ON_EDIT=false run_post_bash "cat > $TEST_TMPDIR/skip_fmt.py" > /dev/null 2>&1
    AFTER=$(cat "$TEST_TMPDIR/skip_fmt.py")
    if [[ "$BEFORE" == "$AFTER" ]]; then
        pass "SNYDER_FORMAT_ON_EDIT=false skips bash redirect formatting"
    else
        fail "SNYDER_FORMAT_ON_EDIT=false should skip formatting" "file was modified"
    fi
else
    skip "format config test" "ruff not installed"
fi

finish
