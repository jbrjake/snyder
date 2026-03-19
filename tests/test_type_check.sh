#!/usr/bin/env bash
# Tests for scripts/type_check.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/type_check.sh"

echo "=== type_check.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir has persona" "Snyder"

# --- Fail closed: language detected, no checker (P2-005) ---

echo ""
echo "Fail closed:"

# Python project but no mypy/pyright (strip PATH)
mkdir -p "$TEST_TMPDIR/py_proj"
echo "x = 1" > "$TEST_TMPDIR/py_proj/main.py"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/py_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Python detected but no checker"; else fail "fails closed when Python detected but no checker" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "fail-closed mentions languages" "language"

# Go project but no go
mkdir -p "$TEST_TMPDIR/go_proj"
echo "module test" > "$TEST_TMPDIR/go_proj/go.mod"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/go_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Go detected but no checker"; else fail "fails closed when Go detected but no checker" "exit $EXIT"; fi

# --- Config gating ---

echo ""
echo "Config gating:"

CLEAN_DIR="$TEST_TMPDIR/clean_for_config"
mkdir -p "$CLEAN_DIR"
OUTPUT=$(SNYDER_STRICT_TYPES=false "$SCRIPT" "$CLEAN_DIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "SNYDER_STRICT_TYPES=false works on empty dir"; else fail "SNYDER_STRICT_TYPES=false" "exit $EXIT"; fi

finish
