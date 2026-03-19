#!/usr/bin/env bash
# setup_project.sh — Check for and report on required tools
# Does NOT install tools automatically — reports what's missing
# Exit code 0 always — this is advisory

set -uo pipefail

PROJECT_DIR="${1:-.}"
MISSING=()
FOUND=()

echo "Snyder's tool inspection report"
echo "================================"
echo ""

# Detect languages first
LANGUAGES=()
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" 2>/dev/null | head -1 | grep -q .; then
    LANGUAGES+=("python")
fi
if [[ -f "$PROJECT_DIR/go.mod" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.go" -not -path "*/.*" 2>/dev/null | head -1 | grep -q .; then
    LANGUAGES+=("go")
fi
if [[ -f "$PROJECT_DIR/Cargo.toml" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.rs" -not -path "*/.*" 2>/dev/null | head -1 | grep -q .; then
    LANGUAGES+=("rust")
fi
if [[ -f "$PROJECT_DIR/Package.swift" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.swift" -not -path "*/.*" 2>/dev/null | head -1 | grep -q .; then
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
if [[ " ${LANGUAGES[*]:-} " =~ " python " ]]; then
    echo "Python:"
    check "ruff" "pip install ruff"
    check "mypy" "pip install mypy"
    check "pytest" "pip install pytest"
    check "bandit" "pip install bandit"
    check "pip-audit" "pip install pip-audit"
    echo ""
fi

# Go tools
if [[ " ${LANGUAGES[*]:-} " =~ " go " ]]; then
    echo "Go:"
    check "go" "https://go.dev/dl/"
    check "gofumpt" "go install mvdan.cc/gofumpt@latest"
    check "golangci-lint" "brew install golangci-lint"
    check "gosec" "go install github.com/securego/gosec/v2/cmd/gosec@latest"
    check "govulncheck" "go install golang.org/x/vuln/cmd/govulncheck@latest"
    echo ""
fi

# Rust tools
if [[ " ${LANGUAGES[*]:-} " =~ " rust " ]]; then
    echo "Rust:"
    check "cargo" "https://rustup.rs/"
    check "rustfmt" "rustup component add rustfmt"
    check "cargo-clippy" "rustup component add clippy"
    check "cargo-deny" "cargo install cargo-deny"
    check "cargo-audit" "cargo install cargo-audit"
    echo ""
fi

# Swift tools
if [[ " ${LANGUAGES[*]:-} " =~ " swift " ]]; then
    echo "Swift:"
    check "swift" "Install Xcode or Swift toolchain"
    check "swiftlint" "brew install swiftlint"
    check "swiftformat" "brew install swiftformat"
    check "periphery" "brew install peripheryapp/periphery/periphery"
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
