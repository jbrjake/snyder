#!/usr/bin/env bash
# _detect.sh — Shared language detection functions
# Source this file: source "$(dirname "${BASH_SOURCE[0]}")/_detect.sh"
#
# Two levels of detection:
#   _has_X_files   — any source files of language X exist (broad, for reporting)
#   _has_X_project — build manifest exists, tools can actually run (strict, for tool invocation)
#
# Scripts that run tools (lint, test, type-check) should use _has_X_project.
# Scripts that report (detect_languages, setup_project) should use _has_X_files.

# --- Python ---
# Python tools (ruff, mypy, pytest) can work on loose .py files without a manifest.
# So _has_python_files and _has_python_project are the same check.
_has_python_files() {
    find "${1:-.}" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" -not -path "*/__pycache__/*" 2>/dev/null | head -1 | grep -q .
}

_has_python_project() {
    _has_python_files "$@"
}

# --- Go ---
_has_go_files() {
    [[ -f "${1:-.}/go.mod" ]] || find "${1:-.}" -maxdepth 3 -name "*.go" -not -path "*/.*" -not -path "*/vendor/*" 2>/dev/null | head -1 | grep -q .
}

_has_go_project() {
    [[ -f "${1:-.}/go.mod" ]]
}

# --- Rust ---
_has_rust_files() {
    [[ -f "${1:-.}/Cargo.toml" ]] || find "${1:-.}" -maxdepth 3 -name "*.rs" -not -path "*/.*" -not -path "*/target/*" 2>/dev/null | head -1 | grep -q .
}

_has_rust_project() {
    [[ -f "${1:-.}/Cargo.toml" ]]
}

# --- Swift ---
_has_swift_files() {
    [[ -f "${1:-.}/Package.swift" ]] || find "${1:-.}" -maxdepth 3 -name "*.swift" -not -path "*/.*" -not -path "*/.build/*" 2>/dev/null | head -1 | grep -q . || ls "${1:-.}"/*.xcodeproj 1>/dev/null 2>&1 || ls "${1:-.}"/*.xcworkspace 1>/dev/null 2>&1
}

_has_swift_project() {
    [[ -f "${1:-.}/Package.swift" ]]
}
