#!/usr/bin/env bash
# lint_project.sh — Full project lint across all detected languages
# Used by Stop hook for quality gate and by CI
# Exit code 0 = all clean, non-zero = violations found

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
FAILURES=0
DETECTED_LANGUAGES=0
# P7-012: Per-language tracking — count languages with tools, not just a boolean
RAN_COUNT=0
REPORT=""

# P3-011: Use real newlines instead of \n to avoid printf %b corrupting backslashes
report() {
    REPORT="${REPORT}${1}"$'\n'
}

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v ruff &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        report "=== Python: ruff check ==="
        if ! ruff check "$PROJECT_DIR" 2>&1; then
            FAILURES=$((FAILURES + 1))
            report "FAIL: ruff found violations"
        else
            report "PASS: ruff check clean"
        fi

        report "=== Python: ruff format --check ==="
        if ! ruff format --check "$PROJECT_DIR" 2>&1; then
            FAILURES=$((FAILURES + 1))
            report "FAIL: ruff format found unformatted files"
        else
            report "PASS: ruff format clean"
        fi
    else
        report "SKIP: ruff not installed (Python linting unavailable)"
    fi
fi

# --- Go ---
if _has_go_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v golangci-lint &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        report "=== Go: golangci-lint ==="
        if ! (cd "$PROJECT_DIR" && golangci-lint run ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            report "FAIL: golangci-lint found violations"
        else
            report "PASS: golangci-lint clean"
        fi
    else
        report "SKIP: golangci-lint not installed (Go linting unavailable)"
    fi

    if command -v gofumpt &>/dev/null; then
        report "=== Go: gofumpt check ==="
        # P11-Q03: Don't swallow gofumpt errors — fail-closed on crash/parse errors
        if UNFORMATTED=$(cd "$PROJECT_DIR" && gofumpt -l . 2>&1); then
            if [[ -n "$UNFORMATTED" ]]; then
                FAILURES=$((FAILURES + 1))
                report "FAIL: gofumpt found unformatted files: $UNFORMATTED"
            else
                report "PASS: gofumpt clean"
            fi
        else
            FAILURES=$((FAILURES + 1))
            report "FAIL: gofumpt error: $UNFORMATTED"
        fi
    fi
fi

# --- Rust ---
if _has_rust_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v cargo &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        report "=== Rust: cargo clippy ==="
        if ! (cd "$PROJECT_DIR" && cargo clippy -- -D warnings 2>&1); then
            FAILURES=$((FAILURES + 1))
            report "FAIL: clippy found violations"
        else
            report "PASS: clippy clean"
        fi

        report "=== Rust: rustfmt check ==="
        if ! (cd "$PROJECT_DIR" && cargo fmt -- --check 2>&1); then
            FAILURES=$((FAILURES + 1))
            report "FAIL: rustfmt found unformatted files"
        else
            report "PASS: rustfmt clean"
        fi
    else
        report "SKIP: cargo not installed (Rust linting unavailable)"
    fi
fi

# --- Swift ---
if _has_swift_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v swiftlint &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        report "=== Swift: swiftlint ==="
        if ! swiftlint lint --strict --path "$PROJECT_DIR" 2>&1; then
            FAILURES=$((FAILURES + 1))
            report "FAIL: swiftlint found violations"
        else
            report "PASS: swiftlint clean"
        fi
    else
        report "SKIP: swiftlint not installed (Swift linting unavailable)"
    fi
fi

# --- Output ---
# P3-011: Use %s not %b to avoid interpreting backslash sequences in lint output
printf '%s' "$REPORT"

if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's verdict: $FAILURES check(s) failed. Not on my watch. Fix these before you even think about calling it done."
    exit 1
elif [[ $DETECTED_LANGUAGES -gt 0 ]] && [[ $RAN_COUNT -lt $DETECTED_LANGUAGES ]]; then
    echo ""
    SKIPPED=$((DETECTED_LANGUAGES - RAN_COUNT))
    echo "Snyder's verdict: FAIL — $SKIPPED of $DETECTED_LANGUAGES language(s) had no linter installed. Snyder fails closed."
    exit 1
else
    echo ""
    echo "Snyder's verdict: All clean. ...Don't let it go to your head."
    exit 0
fi
