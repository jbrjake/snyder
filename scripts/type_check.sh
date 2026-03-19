#!/usr/bin/env bash
# type_check.sh — Run type checker(s) for detected languages
# Used by Stop hook for quality gate
# Exit code 0 = all pass, non-zero = type errors found

set -uo pipefail

PROJECT_DIR="${1:-.}"
FAILURES=0
STRICT="${SNYDER_STRICT_TYPES:-true}"

# --- Python ---
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" 2>/dev/null | head -1 | grep -q .; then
    if command -v mypy &>/dev/null; then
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
if [[ -f "$PROJECT_DIR/go.mod" ]]; then
    if command -v go &>/dev/null; then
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
if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
    if command -v cargo &>/dev/null; then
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
if [[ -f "$PROJECT_DIR/Package.swift" ]]; then
    if command -v swift &>/dev/null; then
        echo "=== Swift: swift build (type check) ==="
        if [[ "$STRICT" == "true" ]]; then
            SWIFT_CMD="swift build -Xswiftc -strict-concurrency=complete"
        else
            SWIFT_CMD="swift build"
        fi
        if ! (cd "$PROJECT_DIR" && $SWIFT_CMD 2>&1); then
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
else
    echo ""
    echo "Snyder says: Types check out. Miracles happen."
    exit 0
fi
