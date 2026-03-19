#!/usr/bin/env bash
# Tests for scripts/setup_project.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/setup_project.sh"

echo "=== setup_project.sh ==="

# --- Always exits 0 (advisory) ---

echo ""
echo "Exit behavior:"

"$SCRIPT" "$TEST_TMPDIR" > /dev/null 2>&1
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi

# --- Output format ---

echo ""
echo "Output format:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
echo "$OUTPUT" | assert_contains "has Snyder header" "Snyder"
echo "$OUTPUT" | assert_contains "has tool inspection label" "tool inspection"
echo "$OUTPUT" | assert_contains "checks jq" "jq"
echo "$OUTPUT" | assert_contains "checks gitleaks" "gitleaks"

# --- Python project ---

echo ""
echo "Language-specific tools:"

PY_DIR="$TEST_TMPDIR/py"
mkdir -p "$PY_DIR/src"
touch "$PY_DIR/src/app.py"
OUTPUT=$("$SCRIPT" "$PY_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "Python section shown for .py files" "Python"
echo "$OUTPUT" | assert_contains "mentions ruff" "ruff"
echo "$OUTPUT" | assert_contains "mentions mypy" "mypy"
echo "$OUTPUT" | assert_contains "mentions pytest" "pytest"

# --- Go project ---

GO_DIR="$TEST_TMPDIR/go"
mkdir -p "$GO_DIR"
touch "$GO_DIR/main.go"
OUTPUT=$("$SCRIPT" "$GO_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "Go section shown for .go files" "Go"
echo "$OUTPUT" | assert_contains "mentions golangci-lint" "golangci-lint"

# --- No languages detected ---

echo ""
echo "Empty project:"

EMPTY_DIR="$TEST_TMPDIR/empty"
mkdir -p "$EMPTY_DIR"
OUTPUT=$("$SCRIPT" "$EMPTY_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "universal tools still checked" "jq"

# --- Tool status markers ---

echo ""
echo "Status markers:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
# Should show [OK] or [!!] for each tool
if echo "$OUTPUT" | grep -qE '\[OK\]|\[!!\]'; then
    pass "output contains status markers"
else
    fail "output contains status markers" "no [OK] or [!!] found"
fi

finish
