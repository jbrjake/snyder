#!/usr/bin/env bash
# type_check.sh — Run type checker(s) for detected languages
# Used by Stop hook for quality gate
# Exit code 0 = all pass, non-zero = type errors found

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
FAILURES=0
DETECTED_LANGUAGES=0
# P7-012: Per-language tracking — count languages with tools, not just a boolean
RAN_COUNT=0
STRICT="${SNYDER_STRICT_TYPES:-true}"

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v mypy &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Python: mypy ==="
        MYPY_ARGS=("$PROJECT_DIR")
        if [[ "$STRICT" == "true" ]]; then
            MYPY_ARGS=("--strict" "${MYPY_ARGS[@]}")
        fi
        if ! mypy "${MYPY_ARGS[@]}" 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: mypy found type errors"
        else
            echo "PASS: mypy clean"
        fi
    elif command -v pyright &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Python: pyright ==="
        if ! pyright "$PROJECT_DIR" 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: pyright found type errors"
        else
            echo "PASS: pyright clean"
        fi
    else
        echo "SKIP: No Python type checker installed (install mypy or pyright)"
    fi
fi

# --- Go ---
# Go's compiler IS the type checker — compilation errors are type errors
if _has_go_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v go &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Go: go vet ==="
        if ! (cd "$PROJECT_DIR" && go vet ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: go vet found issues"
        else
            echo "PASS: go vet clean"
        fi
    fi
fi

# --- Rust ---
# Rust's compiler IS the type checker — cargo check is the fast path
if _has_rust_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v cargo &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Rust: cargo check ==="
        if ! (cd "$PROJECT_DIR" && cargo check 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo check found errors"
        else
            echo "PASS: cargo check clean"
        fi
    fi
fi

# --- Swift ---
# P4-012: Only run swift build for SwiftPM projects, skip xcodeproj-only
if _has_swift_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if [[ ! -f "$PROJECT_DIR/Package.swift" ]]; then
        echo "SKIP: Swift detected via xcodeproj but no Package.swift (xcodebuild required)"
        RAN_COUNT=$((RAN_COUNT + 1))
    elif command -v swift &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Swift: swift build (type check) ==="
        SWIFT_ARGS=(swift build)
        if [[ "$STRICT" == "true" ]]; then
            SWIFT_ARGS+=(-Xswiftc -strict-concurrency=complete)
        fi
        if ! (cd "$PROJECT_DIR" && "${SWIFT_ARGS[@]}" 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: swift build found errors"
        else
            echo "PASS: swift build clean"
        fi
    fi
fi

# --- Output ---
if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder says: $FAILURES type check(s) failed. Types don't lie, and neither do I."
    exit 1
elif [[ $DETECTED_LANGUAGES -gt 0 ]] && [[ $RAN_COUNT -lt $DETECTED_LANGUAGES ]]; then
    echo ""
    SKIPPED=$((DETECTED_LANGUAGES - RAN_COUNT))
    echo "Snyder says: FAIL — $SKIPPED of $DETECTED_LANGUAGES language(s) had no type checker installed. Snyder fails closed."
    exit 1
else
    echo ""
    echo "Snyder says: Types check out. Miracles happen."
    exit 0
fi
