#!/usr/bin/env bash
# detect_languages.sh — Scan project for language indicators
# Outputs detected languages and available tools as JSON
# Used by SessionStart hook to inject context

set -euo pipefail

PROJECT_DIR="${1:-.}"
DETECTED=()
TOOLS=()

# --- Python ---
if find "$PROJECT_DIR" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" -not -path "*/__pycache__/*" 2>/dev/null | head -1 | grep -q .; then
    DETECTED+=("python")
fi
if [[ -f "$PROJECT_DIR/pyproject.toml" ]] || [[ -f "$PROJECT_DIR/setup.py" ]] || [[ -f "$PROJECT_DIR/setup.cfg" ]] || ls "$PROJECT_DIR"/requirements*.txt 1>/dev/null 2>&1 || [[ -f "$PROJECT_DIR/Pipfile" ]]; then
    if [[ ! " ${DETECTED[*]:-} " =~ " python " ]]; then
        DETECTED+=("python")
    fi
fi

# --- Go ---
if [[ -f "$PROJECT_DIR/go.mod" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.go" -not -path "*/.*" -not -path "*/vendor/*" 2>/dev/null | head -1 | grep -q .; then
    DETECTED+=("go")
fi

# --- Rust ---
if [[ -f "$PROJECT_DIR/Cargo.toml" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.rs" -not -path "*/.*" -not -path "*/target/*" 2>/dev/null | head -1 | grep -q .; then
    DETECTED+=("rust")
fi

# --- Swift ---
if [[ -f "$PROJECT_DIR/Package.swift" ]] || find "$PROJECT_DIR" -maxdepth 3 -name "*.swift" -not -path "*/.*" -not -path "*/.build/*" 2>/dev/null | head -1 | grep -q .; then
    DETECTED+=("swift")
fi
if ls "$PROJECT_DIR"/*.xcodeproj 1>/dev/null 2>&1 || ls "$PROJECT_DIR"/*.xcworkspace 1>/dev/null 2>&1; then
    if [[ ! " ${DETECTED[*]:-} " =~ " swift " ]]; then
        DETECTED+=("swift")
    fi
fi

# --- Detect available tools ---
check_tool() {
    if command -v "$1" &>/dev/null; then
        TOOLS+=("$1")
    fi
}

# Python tools
check_tool ruff
check_tool mypy
check_tool pyright
check_tool pytest
check_tool bandit
check_tool pip-audit

# Go tools
check_tool go
check_tool gofumpt
check_tool golangci-lint
check_tool gosec
check_tool govulncheck

# Rust tools
check_tool cargo
check_tool rustfmt
check_tool cargo-clippy
check_tool cargo-deny
check_tool cargo-audit

# Swift tools
check_tool swift
check_tool swiftlint
check_tool swiftformat
check_tool swift-format
check_tool periphery

# Universal tools
check_tool gitleaks
check_tool detect-secrets

# --- Output ---
if [[ ${#DETECTED[@]} -eq 0 ]]; then
    echo "Snyder here. Looked around. No Python, Go, Rust, or Swift detected. You sure there's code in this project, or is it just vibes?"
    exit 0
fi

LANG_LIST=$(printf ', %s' "${DETECTED[@]}")
LANG_LIST="${LANG_LIST:2}"

TOOL_LIST="none found"
if [[ ${#TOOLS[@]} -gt 0 ]]; then
    TOOL_LIST=$(printf ', %s' "${TOOLS[@]}")
    TOOL_LIST="${TOOL_LIST:2}"
fi

echo "Snyder reporting for duty. Detected languages: ${LANG_LIST}. Available tools: ${TOOL_LIST}."

# Also output as JSON for programmatic consumption
LANG_JSON=$(printf '"%s",' "${DETECTED[@]}")
LANG_JSON="[${LANG_JSON%,}]"

TOOL_JSON="[]"
if [[ ${#TOOLS[@]} -gt 0 ]]; then
    TOOL_JSON=$(printf '"%s",' "${TOOLS[@]}")
    TOOL_JSON="[${TOOL_JSON%,}]"
fi

echo "{\"languages\": ${LANG_JSON}, \"tools\": ${TOOL_JSON}}"
