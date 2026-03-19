#!/usr/bin/env bash
# run_tests.sh — Run test suite for detected languages
# Exit code 0 = all tests pass, non-zero = test failures

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
FAILURES=0
RAN_SOMETHING=false

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    if command -v pytest &>/dev/null; then
        echo "=== Python: pytest ==="
        RAN_SOMETHING=true
        PYTEST_ARGS=("$PROJECT_DIR")
        THRESHOLD="${SNYDER_COVERAGE_THRESHOLD:-80}"
        if command -v coverage &>/dev/null || python -c "import pytest_cov" 2>/dev/null; then
            PYTEST_ARGS=("--cov=$PROJECT_DIR" "--cov-fail-under=$THRESHOLD" "${PYTEST_ARGS[@]}")
        fi
        if ! pytest "${PYTEST_ARGS[@]}" 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: pytest found failures"
        else
            echo "PASS: pytest clean"
        fi
    elif [[ -f "$PROJECT_DIR/manage.py" ]]; then
        echo "=== Python: Django test runner ==="
        RAN_SOMETHING=true
        if ! (cd "$PROJECT_DIR" && python manage.py test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Django tests failed"
        else
            echo "PASS: Django tests clean"
        fi
    fi
fi

# --- Go ---
if _has_go_project "$PROJECT_DIR"; then
    if command -v go &>/dev/null; then
        echo "=== Go: go test ==="
        RAN_SOMETHING=true
        if ! (cd "$PROJECT_DIR" && go test -race -cover ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: go test found failures"
        else
            echo "PASS: go test clean"
        fi
    fi
fi

# --- Rust ---
if _has_rust_project "$PROJECT_DIR"; then
    if command -v cargo &>/dev/null; then
        echo "=== Rust: cargo test ==="
        RAN_SOMETHING=true
        if ! (cd "$PROJECT_DIR" && cargo test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo test found failures"
        else
            echo "PASS: cargo test clean"
        fi
    fi
fi

# --- Swift ---
if _has_swift_project "$PROJECT_DIR"; then
    if command -v swift &>/dev/null; then
        echo "=== Swift: swift test ==="
        RAN_SOMETHING=true
        if ! (cd "$PROJECT_DIR" && swift test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: swift test found failures"
        else
            echo "PASS: swift test clean"
        fi
    fi
fi

# --- Output ---
if [[ "$RAN_SOMETHING" == false ]]; then
    echo "Snyder looked for tests. Found nothing. You do write tests, right? ...Right?"
    exit 0
fi

if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's test report: $FAILURES suite(s) failed. Code that doesn't pass its tests is just a suggestion."
    exit 1
else
    echo ""
    echo "Snyder's test report: All tests pass. I almost smiled. Almost."
    exit 0
fi
