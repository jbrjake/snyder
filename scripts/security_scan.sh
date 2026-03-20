#!/usr/bin/env bash
# security_scan.sh — Run security scanners for detected languages
# Exit code 0 = no findings, non-zero = vulnerabilities found

set -uo pipefail

if [[ "${SNYDER_SECURITY_SCAN:-true}" != "true" ]]; then
    echo "Security scanning disabled. Snyder disapproves, but it's your funeral."
    exit 0
fi

PROJECT_DIR="${1:-.}"
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"
FAILURES=0
DETECTED_LANGUAGES=0
# P7-012: Per-language tracking — count languages with tools, not just a boolean
RAN_COUNT=0

# --- Python ---
if _has_python_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    _PY_RAN=false
    if command -v bandit &>/dev/null; then
        _PY_RAN=true
        echo "=== Python: bandit ==="
        if ! bandit -r "$PROJECT_DIR" -ll 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: bandit found security issues"
        else
            echo "PASS: bandit clean"
        fi
    fi

    if command -v pip-audit &>/dev/null; then
        _PY_RAN=true
        echo "=== Python: pip-audit ==="
        if ! pip-audit 2>&1; then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: pip-audit found vulnerable dependencies"
        else
            echo "PASS: pip-audit clean"
        fi
    fi
    [[ "$_PY_RAN" == true ]] && RAN_COUNT=$((RAN_COUNT + 1))
fi

# --- Go ---
if _has_go_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    _GO_RAN=false
    if command -v gosec &>/dev/null; then
        _GO_RAN=true
        echo "=== Go: gosec ==="
        if ! (cd "$PROJECT_DIR" && gosec ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: gosec found security issues"
        else
            echo "PASS: gosec clean"
        fi
    fi

    if command -v govulncheck &>/dev/null; then
        _GO_RAN=true
        echo "=== Go: govulncheck ==="
        if ! (cd "$PROJECT_DIR" && govulncheck ./... 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: govulncheck found vulnerabilities"
        else
            echo "PASS: govulncheck clean"
        fi
    fi
    [[ "$_GO_RAN" == true ]] && RAN_COUNT=$((RAN_COUNT + 1))
fi

# --- Rust ---
if _has_rust_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v cargo-deny &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
        echo "=== Rust: cargo-deny ==="
        if ! (cd "$PROJECT_DIR" && cargo deny check 2>&1); then
            FAILURES=$((FAILURES + 1))
            echo "FAIL: cargo-deny found issues"
        else
            echo "PASS: cargo-deny clean"
        fi
    elif command -v cargo-audit &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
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
if _has_swift_project "$PROJECT_DIR"; then
    DETECTED_LANGUAGES=$((DETECTED_LANGUAGES + 1))
    if command -v periphery &>/dev/null; then
        RAN_COUNT=$((RAN_COUNT + 1))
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
elif [[ $DETECTED_LANGUAGES -gt 0 ]] && [[ $RAN_COUNT -lt $DETECTED_LANGUAGES ]]; then
    echo ""
    SKIPPED=$((DETECTED_LANGUAGES - RAN_COUNT))
    echo "Snyder's security report: FAIL — $SKIPPED of $DETECTED_LANGUAGES language(s) had no scanner installed. Snyder fails closed."
    exit 1
else
    echo ""
    echo "Snyder's security report: No findings. ...I'll be back to check again."
    exit 0
fi
