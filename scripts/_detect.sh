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
#
# Note: Uses `find -print -quit` instead of `find | head -1 | grep -q .`
# to avoid SIGPIPE errors under `set -o pipefail`.

# --- Python ---
# Python tools (ruff, mypy, pytest) work on loose .py files without a manifest,
# unlike Go/Rust/Swift where a build manifest is required for tools to function.
# Therefore _has_python_project is equivalent to _has_python_files.
_has_python_files() {
    [[ -n "$(find "${1:-.}" -maxdepth 3 -name "*.py" -not -path "*/.*" -not -path "*/venv/*" -not -path "*/__pycache__/*" -print -quit 2>/dev/null)" ]]
}

_has_python_project() {
    _has_python_files "$@"
}

# --- Go ---
_has_go_files() {
    [[ -f "${1:-.}/go.mod" ]] || [[ -n "$(find "${1:-.}" -maxdepth 3 -name "*.go" -not -path "*/.*" -not -path "*/vendor/*" -print -quit 2>/dev/null)" ]]
}

_has_go_project() {
    [[ -f "${1:-.}/go.mod" ]]
}

# --- Rust ---
_has_rust_files() {
    [[ -f "${1:-.}/Cargo.toml" ]] || [[ -n "$(find "${1:-.}" -maxdepth 3 -name "*.rs" -not -path "*/.*" -not -path "*/target/*" -print -quit 2>/dev/null)" ]]
}

_has_rust_project() {
    [[ -f "${1:-.}/Cargo.toml" ]]
}

# --- Swift ---
_has_swift_files() {
    [[ -f "${1:-.}/Package.swift" ]] || [[ -n "$(find "${1:-.}" -maxdepth 3 -name "*.swift" -not -path "*/.*" -not -path "*/.build/*" -print -quit 2>/dev/null)" ]] || ls "${1:-.}"/*.xcodeproj 1>/dev/null 2>&1 || ls "${1:-.}"/*.xcworkspace 1>/dev/null 2>&1
}

_has_swift_project() {
    [[ -f "${1:-.}/Package.swift" ]] || ls "${1:-.}"/*.xcodeproj 1>/dev/null 2>&1 || ls "${1:-.}"/*.xcworkspace 1>/dev/null 2>&1
}
