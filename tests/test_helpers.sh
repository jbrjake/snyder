#!/usr/bin/env bash
# test_helpers.sh — Shared test infrastructure for Snyder script tests
# Source this file at the top of each test file.

set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "$TESTS_DIR/../scripts" && pwd)"
PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0
TEST_TMPDIR=""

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
}

# Clean up temp directory
teardown_test_env() {
    if [[ -n "$TEST_TMPDIR" ]] && [[ -d "$TEST_TMPDIR" ]]; then
        rm -rf "$TEST_TMPDIR"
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

# Record pass
pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    echo -e "  ${GREEN}PASS${NC}  $1"
}

# Record failure
fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    echo -e "  ${RED}FAIL${NC}  $1"
    if [[ -n "${2:-}" ]]; then
        echo "        $2"
    fi
}

# Record skip
skip() {
    SKIP_COUNT=$((SKIP_COUNT + 1))
    echo -e "  ${YELLOW}SKIP${NC}  $1 — ${2:-}"
}

# Print summary and exit with appropriate code
finish() {
    local total=$((PASS_COUNT + FAIL_COUNT + SKIP_COUNT))
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "  ${GREEN}$PASS_COUNT passed${NC}, ${RED}$FAIL_COUNT failed${NC}, ${YELLOW}$SKIP_COUNT skipped${NC} (of $total)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    if [[ $FAIL_COUNT -gt 0 ]]; then
        exit 1
    fi
    exit 0
}
