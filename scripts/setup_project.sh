#!/usr/bin/env bash
# setup_project.sh — Check for and report on required tools
# Does NOT install tools automatically — reports what's missing
# Exit code 0 always — this is advisory

set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"

PROJECT_DIR="${1:-.}"
MISSING=()
FOUND=()

echo "Snyder's tool inspection report"
echo "================================"
echo ""

# Detect languages first
LANGUAGES=()
if _has_python_files "$PROJECT_DIR"; then
    LANGUAGES+=("python")
fi
if _has_go_files "$PROJECT_DIR"; then
    LANGUAGES+=("go")
fi
if _has_rust_files "$PROJECT_DIR"; then
    LANGUAGES+=("rust")
fi
if _has_swift_files "$PROJECT_DIR"; then
    LANGUAGES+=("swift")
fi

check() {
    local name="$1"
    local install_hint="$2"
    if command -v "$name" &>/dev/null; then
        local version
        version=$("$name" --version 2>/dev/null | head -1 || echo "installed")
        FOUND+=("$name ($version)")
        echo "  [OK] $name — $version"
    else
        MISSING+=("$name")
        echo "  [!!] $name — NOT FOUND — $install_hint"
    fi
}

# Universal tools
echo "Universal:"
check "jq" "brew install jq"
check "gitleaks" "brew install gitleaks"
echo ""

# Python tools
if [[ " ${LANGUAGES[*]+${LANGUAGES[*]}} " =~ " python " ]]; then
    echo "Python:"
    check "ruff" "pip install ruff"
    check "mypy" "pip install mypy"
    check "pytest" "pip install pytest"
    check "bandit" "pip install bandit"
    check "pip-audit" "pip install pip-audit"
    echo ""
fi

# Go tools
if [[ " ${LANGUAGES[*]+${LANGUAGES[*]}} " =~ " go " ]]; then
    echo "Go:"
    check "go" "https://go.dev/dl/"
    check "gofumpt" "go install mvdan.cc/gofumpt@latest"
    check "golangci-lint" "brew install golangci-lint"
    check "gosec" "go install github.com/securego/gosec/v2/cmd/gosec@latest"
    check "govulncheck" "go install golang.org/x/vuln/cmd/govulncheck@latest"
    echo ""
fi

# Rust tools
if [[ " ${LANGUAGES[*]+${LANGUAGES[*]}} " =~ " rust " ]]; then
    echo "Rust:"
    check "cargo" "https://rustup.rs/"
    check "rustfmt" "rustup component add rustfmt"
    check "cargo-clippy" "rustup component add clippy"
    check "cargo-deny" "cargo install cargo-deny"
    check "cargo-audit" "cargo install cargo-audit"
    echo ""
fi

# Swift tools
if [[ " ${LANGUAGES[*]+${LANGUAGES[*]}} " =~ " swift " ]]; then
    echo "Swift:"
    check "swift" "Install Xcode or Swift toolchain"
    check "swiftlint" "brew install swiftlint"
    check "swiftformat" "brew install swiftformat"
    # P3-017: Correct Homebrew tap is peripherytools, not peripheryapp
    check "periphery" "brew install peripherytools/periphery/periphery"
    echo ""
fi

echo "================================"
echo ""

if [[ ${#MISSING[@]} -eq 0 ]]; then
    echo "All tools present and accounted for. Snyder is... satisfied. For now."
else
    echo "Missing ${#MISSING[@]} tool(s). Snyder recommends you install them before proceeding."
    echo "A codebase without proper tooling is like a city without a police force. Chaos."
fi
