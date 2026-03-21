#!/usr/bin/env bash
# check_coverage.sh — Verify test coverage meets threshold
# Exit code 0 = meets threshold, non-zero = below threshold

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
THRESHOLD="${SNYDER_COVERAGE_THRESHOLD:-80}"
if ! [[ "$THRESHOLD" =~ ^[0-9]+$ ]]; then
    echo "Snyder: Invalid coverage threshold '$THRESHOLD' — must be an integer. Using 80."
    THRESHOLD=80
fi

echo "Coverage threshold: ${THRESHOLD}%"
echo ""

FAILURES=0
DETECTED_LANGUAGES=0
# P7-012: Per-language tracking — count languages with tools, not just a boolean
RAN_COUNT=0

# Additive cleanup: avoids trap clobbering when multiple temp files exist
_CLEANUP_FILES=()
# Guard empty array expansion for bash 3.2 (macOS default) where
# ${arr[@]} on an empty array is an unbound variable under set -u
_cleanup() {
    for f in ${_CLEANUP_FILES[@]+"${_CLEANUP_FILES[@]}"}; do
        rm -f "$f"
    done
}
trap _cleanup EXIT

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v coverage &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Python: coverage report ==="
        if [[ -f "$PROJECT_DIR/.coverage" ]]; then
            # P7-011: Run from PROJECT_DIR so coverage finds .coverage file
            if ! TOTAL=$(cd "$PROJECT_DIR" && coverage report --fail-under="$THRESHOLD" 2>&1); then
                echo "$TOTAL"
                FAILURES=$((FAILURES + 1))
                echo "FAIL: Python coverage below ${THRESHOLD}%"
            else
                echo "$TOTAL"
                echo "PASS: Python coverage meets threshold"
            fi
        else
            # R2-005: Fail-closed — coverage tool exists but no data means tests weren't run with --cov
            echo "FAIL: No .coverage file found — run tests with --cov first"
            FAILURES=$((FAILURES + 1))
        fi
    fi
fi

# --- Go ---
if _has_go_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v go &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Go: coverage ==="
        # P7-009: BSD mktemp requires X's at end of template — suffix prevents randomization
        COVER_TMP=$(mktemp "${TMPDIR:-/tmp}/snyder_cover_XXXXXX")
        _CLEANUP_FILES+=("$COVER_TMP")
        if ! COVER_OUT=$(cd "$PROJECT_DIR" && go test -coverprofile="$COVER_TMP" ./... 2>&1); then
            echo "$COVER_OUT"
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Go tests failed during coverage run"
        elif [[ -f "$COVER_TMP" ]] && [[ -s "$COVER_TMP" ]]; then
            TOTAL_LINE=$(go tool cover -func="$COVER_TMP" | tail -1)
            PERCENT=$(echo "$TOTAL_LINE" | grep -oE '[0-9]+\.[0-9]+' | tail -1 || true)
            if [[ -z "${PERCENT:-}" ]]; then
                # P3-010: Fail-closed — unparseable coverage is a failure, not a skip
                echo "FAIL: Could not parse Go coverage percentage"
                FAILURES=$((FAILURES + 1))
            else
                PERCENT_INT=${PERCENT%.*}
                echo "Go coverage: ${PERCENT}%"
                if [[ "$PERCENT_INT" -lt "$THRESHOLD" ]]; then
                    FAILURES=$((FAILURES + 1))
                    echo "FAIL: Go coverage ${PERCENT}% < ${THRESHOLD}%"
                else
                    echo "PASS: Go coverage meets threshold"
                fi
            fi
        # P11-Q02: Fail-closed when cover profile is empty (no test files in packages)
        else
            echo "FAIL: Go coverage produced no data — ensure packages have test files"
            FAILURES=$((FAILURES + 1))
        fi
    fi
fi

# --- Rust ---
if _has_rust_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v cargo-tarpaulin &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Rust: tarpaulin coverage ==="
        if ! (cd "$PROJECT_DIR" && cargo tarpaulin --fail-under "$THRESHOLD" 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Rust coverage below ${THRESHOLD}%"
        else
            echo "PASS: Rust coverage meets threshold"
        fi
    elif command -v cargo-llvm-cov &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Rust: llvm-cov coverage ==="
        if ! RESULT=$(cd "$PROJECT_DIR" && cargo llvm-cov --fail-under-lines "$THRESHOLD" 2>&1); then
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

# --- Swift ---
# P4-012: Only run swift coverage for SwiftPM projects, skip xcodeproj-only
if _has_swift_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if [[ ! -f "$PROJECT_DIR/Package.swift" ]]; then
        echo "SKIP: Swift detected via xcodeproj but no Package.swift (xcodebuild required)"
        RAN_COUNT=$((RAN_COUNT + 1))
    elif command -v swift &>/dev/null; then
        # P8-007: Increment RAN_COUNT at entry — the tool IS installed regardless of outcome
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Swift: coverage ==="
        if (cd "$PROJECT_DIR" && swift test --enable-code-coverage 2>&1); then
            BIN_PATH=$(cd "$PROJECT_DIR" && swift build --show-bin-path 2>/dev/null)
            PROFDATA=$(find "$PROJECT_DIR/.build" -name "default.profdata" -print -quit 2>/dev/null)
            if [[ -n "$BIN_PATH" ]] && [[ -n "$PROFDATA" ]]; then
                # Find the test binary
                TEST_BIN=$(find "$BIN_PATH" \( -name "*PackageTests" -o -name "*Tests" \) -print -quit 2>/dev/null)
                if [[ -n "$TEST_BIN" ]]; then
                    COV_OUTPUT=$(xcrun llvm-cov report "$TEST_BIN" -instr-profile "$PROFDATA" -ignore-filename-regex='\.build|Tests' 2>/dev/null || true)
                    if [[ -n "$COV_OUTPUT" ]]; then
                        echo "$COV_OUTPUT"
                        PERCENT=$(echo "$COV_OUTPUT" | tail -1 | grep -oE '[0-9]+\.[0-9]+' | head -1)
                        if [[ -n "$PERCENT" ]]; then
                            PERCENT_INT=${PERCENT%.*}
                            echo "Swift coverage: ${PERCENT}%"
                            if [[ "$PERCENT_INT" -lt "$THRESHOLD" ]]; then
                                FAILURES=$((FAILURES + 1))
                                echo "FAIL: Swift coverage ${PERCENT}% < ${THRESHOLD}%"
                            else
                                echo "PASS: Swift coverage meets threshold"
                            fi
                        else
                            # P3-010: Fail-closed — unparseable coverage is a failure
                            echo "FAIL: Could not parse Swift coverage percentage"
                            FAILURES=$((FAILURES + 1))
                        fi
                    else
                        # P3-010: Fail-closed — empty coverage output is a failure
                        echo "FAIL: llvm-cov produced no output"
                        FAILURES=$((FAILURES + 1))
                    fi
                else
                    # P3-010: Fail-closed — missing test binary is a failure
                    echo "FAIL: Could not find test binary for Swift coverage"
                    FAILURES=$((FAILURES + 1))
                fi
            else
                # P3-010: Fail-closed — missing profdata is a failure
                echo "FAIL: Could not find profdata or bin path for Swift coverage"
                FAILURES=$((FAILURES + 1))
            fi
        else
            FAILURES=$((FAILURES + 1))
            echo "FAIL: Swift tests failed during coverage run"
        fi
    fi
fi

# --- Output ---
if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's coverage verdict: Below threshold. Every untested line is a bug waiting to happen. I should know — I've seen them all."
    exit 1
elif [[ $DETECTED_LANGUAGES -gt 0 ]] && [[ $RAN_COUNT -lt $DETECTED_LANGUAGES ]]; then
    echo ""
    SKIPPED=$((DETECTED_LANGUAGES - RAN_COUNT))
    echo "Snyder's coverage verdict: FAIL — $SKIPPED of $DETECTED_LANGUAGES language(s) had no coverage tool installed. Snyder fails closed."
    exit 1
else
    echo ""
    echo "Snyder's coverage verdict: Threshold met. Adequate. Not impressed, but adequate."
    exit 0
fi
