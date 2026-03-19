#!/usr/bin/env bash
# test_helpers.sh — Shared test infrastructure for Snyder script tests
# Source this file at the top of each test file.
#
# Uses temp files for result tracking because assert functions called
# via pipes (echo | assert_contains) run in subshells where variable
# changes don't propagate back to the parent.

set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "$TESTS_DIR/../scripts" && pwd)"
TEST_TMPDIR=""
_RESULTS_FILE=""

# Colors (if terminal supports them)
if [[ -t 1 ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[0;33m'
    NC='\033[0m'
else
    RED=''
    GREEN=''
    YELLOW=''
    NC=''
fi

# Create a fresh temp directory for each test file
setup_test_env() {
    TEST_TMPDIR=$(mktemp -d "${TMPDIR:-/tmp}/snyder-test.XXXXXX")
    _RESULTS_FILE=$(mktemp "${TMPDIR:-/tmp}/snyder-results.XXXXXX")
}

# Clean up temp directory and results file
teardown_test_env() {
    if [[ -n "$TEST_TMPDIR" ]] && [[ -d "$TEST_TMPDIR" ]]; then
        rm -rf "$TEST_TMPDIR"
    fi
    if [[ -n "${_RESULTS_FILE:-}" ]] && [[ -f "$_RESULTS_FILE" ]]; then
        rm -f "$_RESULTS_FILE"
    fi
}

# Run on exit
trap teardown_test_env EXIT

# Assert that a command exits with expected code
# Usage: assert_exit_code <expected> <description> <command...>
assert_exit_code() {
    local expected="$1"
    local desc="$2"
    shift 2
    local actual
    "$@" > /dev/null 2>&1
    actual=$?
    if [[ "$actual" -eq "$expected" ]]; then
        pass "$desc"
    else
        fail "$desc" "expected exit $expected, got $actual"
    fi
}

# Assert that stdout contains a string
# Usage: echo "output" | assert_contains "description" "expected substring"
assert_contains() {
    local desc="$1"
    local expected="$2"
    local output
    output=$(cat)
    if echo "$output" | grep -qF -- "$expected"; then
        pass "$desc"
    else
        fail "$desc" "output did not contain '$expected'"
    fi
}

# Assert that stdout does NOT contain a string
assert_not_contains() {
    local desc="$1"
    local unexpected="$2"
    local output
    output=$(cat)
    if echo "$output" | grep -qF -- "$unexpected"; then
        fail "$desc" "output unexpectedly contained '$unexpected'"
    else
        pass "$desc"
    fi
}

# Assert stdout is valid JSON
assert_valid_json() {
    local desc="$1"
    local output
    output=$(cat)
    if echo "$output" | python3 -m json.tool > /dev/null 2>&1; then
        pass "$desc"
    else
        fail "$desc" "output is not valid JSON: $output"
    fi
}

# Assert that a file exists
assert_file_exists() {
    local desc="$1"
    local path="$2"
    if [[ -f "$path" ]]; then
        pass "$desc"
    else
        fail "$desc" "file not found: $path"
    fi
}

# Record pass — writes to file so it works across subshells (pipes)
pass() {
    echo "PASS" >> "$_RESULTS_FILE"
    echo -e "  ${GREEN}PASS${NC}  $1"
}

# Record failure
fail() {
    echo "FAIL" >> "$_RESULTS_FILE"
    echo -e "  ${RED}FAIL${NC}  $1"
    if [[ -n "${2:-}" ]]; then
        echo "        $2"
    fi
}

# Record skip
skip() {
    echo "SKIP" >> "$_RESULTS_FILE"
    echo -e "  ${YELLOW}SKIP${NC}  $1 — ${2:-}"
}

# Print summary and exit with appropriate code
finish() {
    local pass_count fail_count skip_count total
    pass_count=$(grep -c '^PASS$' "$_RESULTS_FILE" 2>/dev/null || true)
    fail_count=$(grep -c '^FAIL$' "$_RESULTS_FILE" 2>/dev/null || true)
    skip_count=$(grep -c '^SKIP$' "$_RESULTS_FILE" 2>/dev/null || true)
    # Default to 0 if grep produced empty output
    pass_count="${pass_count:-0}"
    fail_count="${fail_count:-0}"
    skip_count="${skip_count:-0}"
    total=$((pass_count + fail_count + skip_count))
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "  ${GREEN}$pass_count passed${NC}, ${RED}$fail_count failed${NC}, ${YELLOW}$skip_count skipped${NC} (of $total)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ $fail_count -gt 0 ]]; then
        exit 1
    fi
    exit 0
}
