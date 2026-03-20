#!/usr/bin/env bash
# Tests for scripts/run_tests.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/run_tests.sh"

echo "=== run_tests.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir has persona" "Snyder"

# --- Fail closed: language detected, no runner (BH-008) ---

echo ""
echo "Fail closed:"

# Python project but no pytest (strip PATH)
mkdir -p "$TEST_TMPDIR/py_proj"
echo "x = 1" > "$TEST_TMPDIR/py_proj/main.py"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/py_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Python detected but no runner"; else fail "fails closed when Python detected but no runner" "exit $EXIT"; fi
# P11-T06: Assert specific fail-closed message, not just exit code
echo "$OUTPUT" | assert_contains "fail-closed mentions languages" "language"
echo "$OUTPUT" | assert_contains "fail-closed mentions Snyder" "Snyder"

# Go project but no go
mkdir -p "$TEST_TMPDIR/go_proj"
echo "module test" > "$TEST_TMPDIR/go_proj/go.mod"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/go_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Go detected but no runner"; else fail "fails closed when Go detected but no runner" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "Go fail-closed mentions Snyder" "Snyder"

finish
