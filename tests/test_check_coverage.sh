#!/usr/bin/env bash
# Tests for scripts/check_coverage.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/check_coverage.sh"

echo "=== check_coverage.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "shows threshold" "Coverage threshold"
echo "$OUTPUT" | assert_contains "has persona" "Snyder"

# --- THRESHOLD validation (BH-005) ---

echo ""
echo "Threshold validation:"

OUTPUT=$(SNYDER_COVERAGE_THRESHOLD="80%" "$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "invalid threshold falls back to 80"; else fail "invalid threshold falls back" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "warns about invalid threshold" "Invalid coverage threshold"

OUTPUT=$(SNYDER_COVERAGE_THRESHOLD="notanumber" "$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "non-numeric threshold falls back to 80"; else fail "non-numeric threshold falls back" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "non-numeric warning" "Invalid"

OUTPUT=$(SNYDER_COVERAGE_THRESHOLD="50" "$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "valid integer threshold accepted"; else fail "valid integer threshold accepted" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "uses specified threshold" "50%"

# --- Python: no .coverage file ---

echo ""
echo "Python coverage:"

mkdir -p "$TEST_TMPDIR/py_cov"
echo "x = 1" > "$TEST_TMPDIR/py_cov/main.py"

# R2-005: Missing .coverage file now fails closed (no longer SKIPs)
if command -v coverage &>/dev/null; then
    OUTPUT=$("$SCRIPT" "$TEST_TMPDIR/py_cov" 2>&1)
    EXIT=$?
    echo "$OUTPUT" | assert_contains "fails without .coverage file" "FAIL"
    # P11-T01: Check for specific "--cov" string, not loose "cov" substring
    echo "$OUTPUT" | assert_contains "mentions --cov" "--cov"
    if [[ $EXIT -ne 0 ]]; then pass "non-zero exit without .coverage"; else fail "non-zero exit without .coverage" "exit $EXIT"; fi
else
    skip "Python coverage tool not installed" "requires coverage"
fi

# --- Fail closed: language detected, no coverage tool (P2-020) ---

echo ""
echo "Fail closed (P2-020):"

# Python project but no coverage tool (strip PATH)
mkdir -p "$TEST_TMPDIR/py_nocov"
echo "x = 1" > "$TEST_TMPDIR/py_nocov/main.py"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/py_nocov" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Python detected but no coverage tool"; else fail "fails closed when Python but no coverage" "exit $EXIT"; fi
# P11-T02: Assert specific fail-closed message to confirm intended code path
echo "$OUTPUT" | assert_contains "fail-closed mentions languages" "language"
echo "$OUTPUT" | assert_contains "fail-closed mentions Snyder" "Snyder"

# Go project but no go (strip PATH)
mkdir -p "$TEST_TMPDIR/go_nocov"
echo "module test" > "$TEST_TMPDIR/go_nocov/go.mod"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/go_nocov" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Go detected but no coverage tool"; else fail "fails closed when Go but no coverage" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "Go fail-closed mentions Snyder" "Snyder"

# Rust project but no cargo (strip PATH)
mkdir -p "$TEST_TMPDIR/rs_nocov"
echo '[package]
name = "test"' > "$TEST_TMPDIR/rs_nocov/Cargo.toml"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/rs_nocov" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Rust detected but no coverage tool"; else fail "fails closed when Rust but no coverage" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "Rust fail-closed mentions Snyder" "Snyder"

finish
