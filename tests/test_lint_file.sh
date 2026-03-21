#!/usr/bin/env bash
# Tests for scripts/lint_file.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/lint_file.sh"

echo "=== lint_file.sh ==="

# Helper: create a file and pipe the hook JSON
run_lint_hook() {
    local file_path="$1"
    echo "{\"tool_input\": {\"file_path\": \"$file_path\"}}" | "$SCRIPT"
}

# --- Config gating ---

echo ""
echo "Configuration:"

# P15-001: Use a real file with lint issues to prove config gate works
if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/config_test.py" << 'PYEOF'
import os
import sys
x = 1
PYEOF
    # With lint ON, this file should produce findings
    OUTPUT_ON=$(run_lint_hook "$TEST_TMPDIR/config_test.py")
    # With lint OFF, should produce no output
    OUTPUT_OFF=$(SNYDER_LINT_ON_EDIT=false run_lint_hook "$TEST_TMPDIR/config_test.py")
    if [[ -n "$OUTPUT_ON" ]] && [[ -z "$OUTPUT_OFF" ]]; then
        pass "SNYDER_LINT_ON_EDIT=false skips linting (verified with bad file)"
    else
        fail "SNYDER_LINT_ON_EDIT=false skips linting" "on='$OUTPUT_ON' off='$OUTPUT_OFF'"
    fi
else
    skip "lint config test" "ruff not installed"
fi

# --- Edge cases ---

echo ""
echo "Edge cases:"

# Non-existent file
OUTPUT=$(run_lint_hook "/nonexistent/path.py")
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "non-existent file exits 0"; else fail "non-existent file exits 0" "exit $EXIT"; fi

# Empty file path
OUTPUT=$(echo '{"tool_input": {}}' | "$SCRIPT")
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty file_path exits 0"; else fail "empty file_path exits 0" "exit $EXIT"; fi

# Unknown extension
touch "$TEST_TMPDIR/readme.txt"
OUTPUT=$(run_lint_hook "$TEST_TMPDIR/readme.txt")
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "unknown extension exits 0"; else fail "unknown extension exits 0" "exit $EXIT"; fi
if [[ -z "$OUTPUT" ]]; then pass "unknown extension produces no output"; else fail "unknown extension produces no output" "got: $OUTPUT"; fi

# --- JSON output validity ---

echo ""
echo "JSON output:"

# Create a Python file with a known lint issue (if ruff is available)
if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/bad.py" << 'PYEOF'
import os
import sys
x = 1
PYEOF
    OUTPUT=$(run_lint_hook "$TEST_TMPDIR/bad.py")
    EXIT=$?
    if [[ "$EXIT" -eq 0 ]]; then pass "Python lint exits 0 (never blocks)"; else fail "Python lint exits 0" "exit $EXIT"; fi
    # P11-T04: bad.py has unused imports (F401) — ruff should always produce findings here
    if [[ -n "$OUTPUT" ]]; then
        echo "$OUTPUT" | assert_valid_json "Python lint output is valid JSON"
        echo "$OUTPUT" | assert_contains "output has additionalContext" "additionalContext"
        echo "$OUTPUT" | assert_contains "output has Snyder attribution" "Snyder"
    else
        fail "bad.py should produce lint findings" "no output from ruff on file with unused imports"
    fi

    # Clean file should produce no output
    cat > "$TEST_TMPDIR/clean.py" << 'PYEOF'
x = 1
PYEOF
    OUTPUT=$(run_lint_hook "$TEST_TMPDIR/clean.py")
    if [[ -z "$OUTPUT" ]]; then pass "clean Python file produces no output"; else fail "clean Python file should produce no output" "got: $OUTPUT"; fi
else
    skip "Python lint JSON test" "ruff not installed"
fi

# --- Never exits 2 ---

echo ""
echo "Safety:"

# Even with errors, should never exit 2
if command -v ruff &>/dev/null; then
    cat > "$TEST_TMPDIR/terrible.py" << 'PYEOF'
import os, sys, json, re, math, collections, itertools, functools
exec("print('evil')")
eval("1+1")
PYEOF
    # P11-T05: Script always exits 0 by contract — assert that directly
    run_lint_hook "$TEST_TMPDIR/terrible.py" > /dev/null 2>&1
    EXIT=$?
    if [[ "$EXIT" -eq 0 ]]; then pass "exits 0 even with many violations"; else fail "should always exit 0" "exit $EXIT"; fi
else
    skip "never exits 2 test" "ruff not installed"
fi

finish
