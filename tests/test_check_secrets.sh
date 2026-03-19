#!/usr/bin/env bash
# Tests for scripts/check_secrets.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/check_secrets.sh"

echo "=== check_secrets.sh ==="

echo ""
echo "Tool availability:"

if command -v gitleaks &>/dev/null; then
    # --- gitleaks available ---
    CLEAN_DIR="$TEST_TMPDIR/clean"
    mkdir -p "$CLEAN_DIR"
    echo "hello world" > "$CLEAN_DIR/readme.txt"

    OUTPUT=$("$SCRIPT" "$CLEAN_DIR" 2>&1)
    EXIT=$?
    if [[ "$EXIT" -eq 0 ]]; then pass "clean dir passes gitleaks"; else fail "clean dir passes gitleaks" "exit $EXIT"; fi
    echo "$OUTPUT" | assert_contains "reports gitleaks scan" "gitleaks"
elif command -v detect-secrets &>/dev/null; then
    CLEAN_DIR="$TEST_TMPDIR/clean"
    mkdir -p "$CLEAN_DIR"
    echo "hello world" > "$CLEAN_DIR/readme.txt"

    OUTPUT=$("$SCRIPT" "$CLEAN_DIR" 2>&1)
    EXIT=$?
    if [[ "$EXIT" -eq 0 ]]; then pass "clean dir passes detect-secrets"; else fail "clean dir passes detect-secrets" "exit $EXIT"; fi
else
    # Neither tool installed — should FAIL closed (exit 1)
    OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
    EXIT=$?
    if [[ "$EXIT" -eq 1 ]]; then pass "fails closed (exit 1) when no tool installed"; else fail "fails closed when no tool installed" "exit $EXIT, expected 1"; fi
    echo "$OUTPUT" | assert_contains "mentions missing tools" "FAIL"
    echo "$OUTPUT" | assert_contains "has Snyder voice" "Snyder"
    echo "$OUTPUT" | assert_contains "suggests install command" "gitleaks"
fi

finish
