#!/usr/bin/env bash
# run_tests.sh — Run test suite for detected languages
# Exit code 0 = all tests pass, non-zero = test failures

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
FAILURES=0
# P7-012: Per-language tracking — count languages with tools, not just a boolean
RAN_COUNT=0
DETECTED_LANGUAGES=0

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v pytest &>/dev/null; then
        echo "=== Python: pytest ==="
        RAN_COUNT=$((RAN_COUNT + 1))
        PYTEST_ARGS=("$PROJECT_DIR")
        # P3-009: Use python3, not python (bare python missing on modern macOS/Linux)
        # P11-Q01: Only inject --cov when pytest-cov is importable (coverage CLI alone won't work)
        if python3 -c "import pytest_cov" 2>/dev/null; then
            PYTEST_ARGS=("--cov=$PROJECT_DIR" "${PYTEST_ARGS[@]}")
        fi
        if ! pytest "${PYTEST_ARGS[@]}" 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: pytest found test failures"
        else
            echo "PASS: pytest clean"
        fi
    elif [[ -f "$PROJECT_DIR/manage.py" ]]; then
        echo "=== Python: Django test runner ==="
        RAN_COUNT=$((RAN_COUNT + 1))
        # P3-009: Use python3, not python
        if ! (cd "$PROJECT_DIR" && python3 manage.py test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Django tests failed"
        else
            echo "PASS: Django tests clean"
        fi
    fi
fi

# --- Go ---
if _has_go_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v go &>/dev/null; then
        echo "=== Go: go test ==="
        RAN_COUNT=$((RAN_COUNT + 1))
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
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v cargo &>/dev/null; then
        echo "=== Rust: cargo test ==="
        RAN_COUNT=$((RAN_COUNT + 1))
        if ! (cd "$PROJECT_DIR" && cargo test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo test found failures"
        else
            echo "PASS: cargo test clean"
        fi
    fi
fi

# --- Swift ---
# P4-012: Only run swift test for SwiftPM projects (Package.swift), skip xcodeproj-only
if _has_swift_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if [[ ! -f "$PROJECT_DIR/Package.swift" ]]; then
        echo "SKIP: Swift detected via xcodeproj but no Package.swift (xcodebuild required)"
        RAN_COUNT=$((RAN_COUNT + 1))
    elif command -v swift &>/dev/null; then
        echo "=== Swift: swift test ==="
        RAN_COUNT=$((RAN_COUNT + 1))
        if ! (cd "$PROJECT_DIR" && swift test 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: swift test found failures"
        else
            echo "PASS: swift test clean"
        fi
    fi
fi

# --- Output ---
if [[ $RAN_COUNT -eq 0 ]] && [[ $DETECTED_LANGUAGES -gt 0 ]]; then
    echo "Snyder looked for tests in $DETECTED_LANGUAGES language(s). No test runner installed. Snyder fails closed."
    exit 1
elif [[ $DETECTED_LANGUAGES -gt 0 ]] && [[ $RAN_COUNT -lt $DETECTED_LANGUAGES ]]; then
    SKIPPED=$((DETECTED_LANGUAGES - RAN_COUNT))
    echo "Snyder looked for tests: $SKIPPED of $DETECTED_LANGUAGES language(s) had no test runner. Snyder fails closed."
    exit 1
elif [[ $RAN_COUNT -eq 0 ]]; then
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
