#!/usr/bin/env bash
# Tests for scripts/format_file.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/format_file.sh"

echo "=== format_file.sh ==="

# Helper
run_format_hook() {
    local file_path="$1"
    echo "{\"tool_input\": {\"file_path\": \"$file_path\"}}" | "$SCRIPT"
}

# --- Config gating ---

echo ""
echo "Configuration:"

# P7-019: Create ugly file, run with flag disabled, verify file is UNCHANGED
cat > "$TEST_TMPDIR/config_test.py" << 'PYEOF'
x  =   1
y=2
PYEOF
BEFORE=$(cat "$TEST_TMPDIR/config_test.py")
SNYDER_FORMAT_ON_EDIT=false run_format_hook "$TEST_TMPDIR/config_test.py" > /dev/null 2>&1
AFTER=$(cat "$TEST_TMPDIR/config_test.py")
if [[ "$BEFORE" == "$AFTER" ]]; then pass "SNYDER_FORMAT_ON_EDIT=false skips formatting (file unchanged)"; else fail "SNYDER_FORMAT_ON_EDIT=false should not format" "file was modified"; fi

# --- Always exits 0 ---

echo ""
echo "Safety (always exit 0):"

run_format_hook "/nonexistent/file.py" > /dev/null 2>&1
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "non-existent file exits 0"; else fail "non-existent file exits 0" "exit $EXIT"; fi

echo '{"tool_input": {}}' | "$SCRIPT" > /dev/null 2>&1
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty file_path exits 0"; else fail "empty file_path exits 0" "exit $EXIT"; fi

touch "$TEST_TMPDIR/readme.txt"
run_format_hook "$TEST_TMPDIR/readme.txt" > /dev/null 2>&1
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "unknown extension exits 0"; else fail "unknown extension exits 0" "exit $EXIT"; fi

echo '' | "$SCRIPT" > /dev/null 2>&1
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty input exits 0"; else fail "empty input exits 0" "exit $EXIT"; fi

# --- Python formatting ---

echo ""
echo "Python formatting:"

if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/ugly.py" << 'PYEOF'
x  =   1
y=2
z =    [   1,2,     3 ]
PYEOF
    BEFORE=$(cat "$TEST_TMPDIR/ugly.py")
    run_format_hook "$TEST_TMPDIR/ugly.py" > /dev/null 2>&1
    AFTER=$(cat "$TEST_TMPDIR/ugly.py")
    if [[ "$BEFORE" != "$AFTER" ]]; then
        pass "ruff formats Python file in place"
    else
        fail "ruff should have reformatted ugly.py" "file unchanged after formatting"
    fi
else
    skip "Python formatting test" "ruff not installed"
fi

# --- Reads filePath (camelCase) variant ---

echo ""
echo "Input variants:"

# P11-T03: Use content-based assertion to prove filePath is actually read
if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/camel.py" << 'PYEOF'
x  =   1
PYEOF
    BEFORE=$(cat "$TEST_TMPDIR/camel.py")
    echo '{"tool_input": {"filePath": "'"$TEST_TMPDIR/camel.py"'"}}' | "$SCRIPT" > /dev/null 2>&1
    AFTER=$(cat "$TEST_TMPDIR/camel.py")
    if [[ "$BEFORE" != "$AFTER" ]]; then
        pass "reads filePath (camelCase) and formats"
    else
        fail "filePath variant should trigger formatting" "file unchanged"
    fi
else
    skip "filePath variant test" "ruff not installed"
fi

# --- Non-Python extensions (exit 0 even without formatters) ---

echo ""
echo "Other extensions:"

touch "$TEST_TMPDIR/main.go"
run_format_hook "$TEST_TMPDIR/main.go" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass ".go file exits 0"; else fail ".go file exits 0"; fi

touch "$TEST_TMPDIR/lib.rs"
run_format_hook "$TEST_TMPDIR/lib.rs" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass ".rs file exits 0"; else fail ".rs file exits 0"; fi

touch "$TEST_TMPDIR/App.swift"
run_format_hook "$TEST_TMPDIR/App.swift" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass ".swift file exits 0"; else fail ".swift file exits 0"; fi

finish
