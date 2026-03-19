#!/usr/bin/env bash
# run_all.sh — Run all Snyder script tests
# Usage: ./tests/run_all.sh

set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOTAL_PASS=0
TOTAL_FAIL=0
TOTAL_SKIP=0
FAILED_SUITES=()

echo "Snyder Test Suite"
echo "================="
echo ""

for test_file in "$TESTS_DIR"/test_*.sh; do
    echo ""
    bash "$test_file"
    EXIT=$?
    if [[ "$EXIT" -ne 0 ]]; then
        FAILED_SUITES+=("$(basename "$test_file")")
    fi
done

echo ""
echo ""
echo "================="
if [[ ${#FAILED_SUITES[@]} -eq 0 ]]; then
    echo "All test suites passed."
    exit 0
else
    echo "FAILED suites: ${FAILED_SUITES[*]}"
    exit 1
fi
