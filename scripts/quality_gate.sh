#!/usr/bin/env bash
# quality_gate.sh — Run full quality gate (lint + type check + tests)
# Runs ALL checks and reports ALL failures, not just the first one
# Used by Stop hook to give complete feedback in a single pass
# Exit code 0 = all pass, non-zero = at least one check failed

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE_FAILURES=0

echo "=== Snyder Quality Gate ==="
echo ""

# Run lint
"$SCRIPT_DIR/lint_project.sh" "$@"
LINT_EXIT=$?
if [[ $LINT_EXIT -ne 0 ]]; then
    GATE_FAILURES=$((GATE_FAILURES + 1))
fi
echo ""

# Run type check
"$SCRIPT_DIR/type_check.sh" "$@"
TYPE_EXIT=$?
if [[ $TYPE_EXIT -ne 0 ]]; then
    GATE_FAILURES=$((GATE_FAILURES + 1))
fi
echo ""

# Run tests
"$SCRIPT_DIR/run_tests.sh" "$@"
TEST_EXIT=$?
if [[ $TEST_EXIT -ne 0 ]]; then
    GATE_FAILURES=$((GATE_FAILURES + 1))
fi

echo ""
if [[ $GATE_FAILURES -gt 0 ]]; then
    echo "Snyder's gate verdict: $GATE_FAILURES of 3 checks failed. You know what you need to do."
    exit 1
else
    echo "Snyder's gate verdict: All checks passed. ...I'm as surprised as you are."
    exit 0
fi
