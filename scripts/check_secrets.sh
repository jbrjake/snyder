#!/usr/bin/env bash
# check_secrets.sh — Run secret detection (gitleaks / detect-secrets)
# Exit code 0 = no secrets found, non-zero = secrets detected

set -uo pipefail

PROJECT_DIR="${1:-.}"

if command -v gitleaks &>/dev/null; then
    echo "=== Secret scan: gitleaks ==="
    if ! gitleaks detect --source "$PROJECT_DIR" --no-git 2>&1; then
        echo ""
        echo "Snyder found secrets in the codebase. This is not a drill. Remove them NOW before they end up in git history forever."
        exit 1
    else
        echo "PASS: No secrets detected by gitleaks"
        exit 0
    fi
elif command -v detect-secrets &>/dev/null; then
    echo "=== Secret scan: detect-secrets ==="
    RESULTS=$(cd "$PROJECT_DIR" && detect-secrets scan 2>&1) || {
        echo "detect-secrets scan failed. Snyder fails closed — install or fix detect-secrets."
        exit 1
    }
    # detect-secrets outputs JSON — check if results array is non-empty
    HAS_SECRETS=$(echo "$RESULTS" | jq '.results | to_entries | length' 2>/dev/null)
    if [[ -z "$HAS_SECRETS" ]]; then
        echo "detect-secrets produced invalid output. Snyder fails closed."
        exit 1
    fi
    if [[ "$HAS_SECRETS" -gt 0 ]]; then
        echo "$RESULTS" | jq '.results' 2>/dev/null
        echo ""
        echo "Snyder found potential secrets. I've seen careers end over less. Clean this up."
        exit 1
    else
        echo "PASS: No secrets detected"
        exit 0
    fi
else
    echo "FAIL: Neither gitleaks nor detect-secrets installed. Snyder fails closed — install one of them."
    echo "  brew install gitleaks    OR    pip install detect-secrets"
    exit 1
fi
