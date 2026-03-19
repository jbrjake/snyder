#!/usr/bin/env bash
# Tests for scripts/lint_project.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/lint_project.sh"

echo "=== lint_project.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir has persona" "Snyder"

# --- Fail closed: language detected, no linter (P2-004) ---

echo ""
echo "Fail closed:"

# Python project but no ruff (strip PATH)
mkdir -p "$TEST_TMPDIR/py_proj"
echo "x = 1" > "$TEST_TMPDIR/py_proj/main.py"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/py_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Python detected but no linter"; else fail "fails closed when Python detected but no linter" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "fail-closed mentions languages" "language"

# Go project but no golangci-lint
mkdir -p "$TEST_TMPDIR/go_proj"
echo "module test" > "$TEST_TMPDIR/go_proj/go.mod"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/go_proj" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Go detected but no linter"; else fail "fails closed when Go detected but no linter" "exit $EXIT"; fi

# --- With ruff installed ---

echo ""
echo "With tools:"

if command -v ruff &>/dev/null; then
    mkdir -p "$TEST_TMPDIR/py_clean"
    echo "x = 1" > "$TEST_TMPDIR/py_clean/main.py"
    OUTPUT=$("$SCRIPT" "$TEST_TMPDIR/py_clean" 2>&1)
    EXIT=$?
    if [[ $EXIT -eq 0 ]]; then pass "clean Python project passes"; else fail "clean Python project passes" "exit $EXIT"; fi
else
    skip "ruff not installed" "requires ruff"
fi

finish
