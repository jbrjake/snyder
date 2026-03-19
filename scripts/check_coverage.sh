#!/usr/bin/env bash
# check_coverage.sh — Verify test coverage meets threshold
# Exit code 0 = meets threshold, non-zero = below threshold

set -uo pipefail

PROJECT_DIR="${1:-.}"
THRESHOLD="${SNYDER_COVERAGE_THRESHOLD:-80}"

echo "Coverage threshold: ${THRESHOLD}%"
echo ""

FAILURES=0

# --- Python ---
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" 2>/dev/null | head -1 | grep -q .; then
    if command -v coverage &>/dev/null; then
        echo "=== Python: coverage report ==="
        if [[ -f "$PROJECT_DIR/.coverage" ]]; then
            TOTAL=$(coverage report --fail-under="$THRESHOLD" 2>&1)
            if [[ $? -ne 0 ]]; then
                echo "$TOTAL"
                FAILURES=$((FAILURES + 1))
                echo "FAIL: Python coverage below ${THRESHOLD}%"
            else
                echo "$TOTAL"
                echo "PASS: Python coverage meets threshold"
            fi
        else
            echo "SKIP: No .coverage file found — run tests with --cov first"
        fi
    fi
fi

# --- Go ---
if [[ -f "$PROJECT_DIR/go.mod" ]]; then
    if command -v go &>/dev/null; then
        echo "=== Go: coverage ==="
        COVER_OUT=$(cd "$PROJECT_DIR" && go test -coverprofile=/tmp/snyder_cover.out ./... 2>&1)
        if [[ -f /tmp/snyder_cover.out ]]; then
            TOTAL_LINE=$(go tool cover -func=/tmp/snyder_cover.out | tail -1)
            PERCENT=$(echo "$TOTAL_LINE" | grep -oE '[0-9]+\.[0-9]+' | tail -1)
            PERCENT_INT=${PERCENT%.*}
            echo "Go coverage: ${PERCENT}%"
            if [[ "$PERCENT_INT" -lt "$THRESHOLD" ]]; then
                FAILURES=$((FAILURES + 1))
                echo "FAIL: Go coverage ${PERCENT}% < ${THRESHOLD}%"
            else
                echo "PASS: Go coverage meets threshold"
            fi
            rm -f /tmp/snyder_cover.out
        fi
    fi
fi

# --- Rust ---
if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
    if command -v cargo-tarpaulin &>/dev/null; then
        echo "=== Rust: tarpaulin coverage ==="
        if ! (cd "$PROJECT_DIR" && cargo tarpaulin --fail-under "$THRESHOLD" 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Rust coverage below ${THRESHOLD}%"
        else
            echo "PASS: Rust coverage meets threshold"
        fi
    elif command -v cargo-llvm-cov &>/dev/null; then
        echo "=== Rust: llvm-cov coverage ==="
        RESULT=$(cd "$PROJECT_DIR" && cargo llvm-cov --fail-under-lines "$THRESHOLD" 2>&1)
        if [[ $? -ne 0 ]]; then
            echo "$RESULT"
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Rust coverage below ${THRESHOLD}%"
        else
            echo "$RESULT"
            echo "PASS: Rust coverage meets threshold"
        fi
    else
        echo "SKIP: No Rust coverage tool (install cargo-tarpaulin or cargo-llvm-cov)"
    fi
fi

# --- Output ---
if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's coverage verdict: Below threshold. Every untested line is a bug waiting to happen. I should know — I've seen them all."
    exit 1
else
    echo ""
    echo "Snyder's coverage verdict: Threshold met. Adequate. Not impressed, but adequate."
    exit 0
fi
