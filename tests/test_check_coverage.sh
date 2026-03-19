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
touch "$TEST_TMPDIR/py_cov/pyproject.toml"

if command -v coverage &>/dev/null; then
    OUTPUT=$("$SCRIPT" "$TEST_TMPDIR/py_cov" 2>&1)
    echo "$OUTPUT" | assert_contains "skips without .coverage file" "SKIP"
else
    skip "Python coverage tool not installed" "requires coverage"
fi

finish
