#!/usr/bin/env bash
# Tests for scripts/quality_gate.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/quality_gate.sh"

echo "=== quality_gate.sh ==="

# --- Basic execution ---

echo ""
echo "Basic execution:"

# Empty dir with no languages — all sub-scripts should pass (nothing to check)
OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty dir passes gate"; else fail "empty dir passes gate" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "shows gate verdict" "Snyder"
echo "$OUTPUT" | assert_contains "runs quality gate header" "Quality Gate"

# --- Output includes all three checks ---

echo ""
echo "All checks run:"

# With no languages, all three scripts should still run (and pass/skip)
OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
# The quality gate runs lint_project, type_check, and run_tests
# With no detected languages, they should all produce some output
# (even if just "all clean" messages)
# P11-T08: Assert each sub-script produced output, not just a count of "Snyder"
# P12-T01: Use "All clean" which is unique to lint_project.sh success output
echo "$OUTPUT" | assert_contains "gate ran lint" "All clean"
echo "$OUTPUT" | assert_contains "gate ran type check" "Types"
# P15-010: Verify run_tests.sh produced output
echo "$OUTPUT" | assert_contains "gate ran tests" "tests"
echo "$OUTPUT" | assert_contains "gate produced final verdict" "gate verdict"

# --- Script references ---

echo ""
echo "Sub-script invocation:"

# Verify quality_gate.sh references the correct scripts
SCRIPT_CONTENT=$(cat "$SCRIPT")
echo "$SCRIPT_CONTENT" | assert_contains "calls lint_project.sh" "lint_project.sh"
echo "$SCRIPT_CONTENT" | assert_contains "calls type_check.sh" "type_check.sh"
echo "$SCRIPT_CONTENT" | assert_contains "calls run_tests.sh" "run_tests.sh"

# --- P3-008: Failure path (exit 2) behavioral test ---

echo ""
echo "Failure path (P3-008):"

# Create a project with a detected language but no tools (fail-closed triggers)
FAIL_DIR="$TEST_TMPDIR/failing_project"
mkdir -p "$FAIL_DIR"
echo 'module example.com/test' > "$FAIL_DIR/go.mod"
touch "$FAIL_DIR/main.go"

# Run with a minimal PATH that has bash/coreutils but no Go tools
# This triggers fail-closed in lint_project.sh (Go detected, no golangci-lint)
# and run_tests.sh (Go detected, no go binary)
# P4-014: Single invocation captures both output and exit code
MINIMAL_PATH="/usr/bin:/bin"
OUTPUT=$(PATH="$MINIMAL_PATH" "$SCRIPT" "$FAIL_DIR" 2>&1) ; EXIT=$?
if [[ "$EXIT" -eq 2 ]]; then
    pass "exits 2 when checks fail"
else
    fail "exits 2 when checks fail" "exit $EXIT"
fi
echo "$OUTPUT" | assert_contains "failure message mentions failed checks" "failed"

# Verify the gate ran all checks even though one failed
echo "$OUTPUT" | assert_contains "gate still runs all checks on failure" "gate verdict"

# --- SNYDER_QUALITY_GATE env var ---

echo ""
echo "Quality gate disable:"

OUTPUT=$(SNYDER_QUALITY_GATE=false "$SCRIPT" "$FAIL_DIR" 2>&1)
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "SNYDER_QUALITY_GATE=false exits 0"; else fail "SNYDER_QUALITY_GATE=false exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "disabled message present" "disabled"
echo "$OUTPUT" | assert_not_contains "does not run quality gate" "Quality Gate"

finish
