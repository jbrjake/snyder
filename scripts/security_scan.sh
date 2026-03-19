#!/usr/bin/env bash
# security_scan.sh — Run security scanners for detected languages
# Exit code 0 = no findings, non-zero = vulnerabilities found

set -uo pipefail

if [[ "${SNYDER_SECURITY_SCAN:-true}" != "true" ]]; then
    echo "Security scanning disabled. Snyder disapproves, but it's your funeral."
    exit 0
fi

PROJECT_DIR="${1:-.}"
FAILURES=0

# --- Python ---
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" 2>/dev/null | head -1 | grep -q .; then
    if command -v bandit &>/dev/null; then
        echo "=== Python: bandit ==="
        if ! bandit -r "$PROJECT_DIR" -ll 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: bandit found security issues"
        else
            echo "PASS: bandit clean"
        fi
    fi

    if command -v pip-audit &>/dev/null; then
        echo "=== Python: pip-audit ==="
        if ! pip-audit 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: pip-audit found vulnerable dependencies"
        else
            echo "PASS: pip-audit clean"
        fi
    fi
fi

# --- Go ---
if [[ -f "$PROJECT_DIR/go.mod" ]]; then
    if command -v gosec &>/dev/null; then
        echo "=== Go: gosec ==="
        if ! (cd "$PROJECT_DIR" && gosec ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: gosec found security issues"
        else
            echo "PASS: gosec clean"
        fi
    fi

    if command -v govulncheck &>/dev/null; then
        echo "=== Go: govulncheck ==="
        if ! (cd "$PROJECT_DIR" && govulncheck ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: govulncheck found vulnerabilities"
        else
            echo "PASS: govulncheck clean"
        fi
    fi
fi

# --- Rust ---
if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
    if command -v cargo-deny &>/dev/null; then
        echo "=== Rust: cargo-deny ==="
        if ! (cd "$PROJECT_DIR" && cargo deny check 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo-deny found issues"
        else
            echo "PASS: cargo-deny clean"
        fi
    elif command -v cargo-audit &>/dev/null; then
        echo "=== Rust: cargo-audit ==="
        if ! (cd "$PROJECT_DIR" && cargo audit 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo-audit found vulnerabilities"
        else
            echo "PASS: cargo-audit clean"
        fi
    fi
fi

# --- Swift ---
if [[ -f "$PROJECT_DIR/Package.swift" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.swift" -not -path "*/.*" -not -path "*/.build/*" 2>/dev/null | head -1 | grep -q .; then
    if command -v periphery &>/dev/null; then
        echo "=== Swift: periphery (dead code) ==="
        if ! (cd "$PROJECT_DIR" && periphery scan --strict 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: periphery found dead code"
        else
            echo "PASS: periphery clean"
        fi
    fi
fi

# --- Output ---
if [[ $FAILURES -gt 0 ]]; then
    echo ""
    echo "Snyder's security report: $FAILURES scanner(s) found issues. You want to ship vulnerabilities? Not while I'm here."
    exit 1
else
    echo ""
    echo "Snyder's security report: No findings. ...I'll be back to check again."
    exit 0
fi
