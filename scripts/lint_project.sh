#!/usr/bin/env bash
# lint_project.sh — Full project lint across all detected languages
# Used by Stop hook for quality gate and by CI
# Exit code 0 = all clean, non-zero = violations found

set -uo pipefail

PROJECT_DIR="${1:-.}"
FAILURES=0
REPORT=""

report() {
    REPORT="${REPORT}$1\n"
}

# --- Python ---
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" 2>/dev/null | head -1 | grep -q .; then
    if command -v ruff &>/dev/null; then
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
if [[ -f "$PROJECT_DIR/go.mod" ]]; then
    if command -v golangci-lint &>/dev/null; then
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
        UNFORMATTED=$(cd "$PROJECT_DIR" && gofumpt -l . 2>/dev/null || true)
        if [[ -n "$UNFORMATTED" ]]; then
            FAILURES=$((FAILURES + 1))
            report "FAIL: gofumpt found unformatted files: $UNFORMATTED"
        else
            report "PASS: gofumpt clean"
        fi
    fi
fi

# --- Rust ---
if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
    if command -v cargo &>/dev/null; then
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
if [[ -f "$PROJECT_DIR/Package.swift" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.swift" -not -path "*/.*" 2>/dev/null | head -1 | grep -q .; then
    if command -v swiftlint &>/dev/null; then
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
echo -e "$REPORT"

if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's verdict: $FAILURES check(s) failed. Not on my watch. Fix these before you even think about calling it done."
    exit 1
else
    echo ""
    echo "Snyder's verdict: All clean. ...Don't let it go to your head."
    exit 0
fi
