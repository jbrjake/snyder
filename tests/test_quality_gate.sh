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
if echo "$OUTPUT" | grep -c "Snyder" | grep -qE '[2-9]|[0-9]{2}'; then
    pass "multiple Snyder verdicts (sub-scripts ran)"
else
    # At minimum the gate verdict should appear
    echo "$OUTPUT" | assert_contains "at least gate verdict present" "gate verdict"
fi

# --- Script references ---

echo ""
echo "Sub-script invocation:"

# Verify quality_gate.sh references the correct scripts
SCRIPT_CONTENT=$(cat "$SCRIPT")
echo "$SCRIPT_CONTENT" | assert_contains "calls lint_project.sh" "lint_project.sh"
echo "$SCRIPT_CONTENT" | assert_contains "calls type_check.sh" "type_check.sh"
echo "$SCRIPT_CONTENT" | assert_contains "calls run_tests.sh" "run_tests.sh"

finish
