#!/usr/bin/env bash
# format_file.sh — Auto-format a single file by extension
# Called by PostToolUse hook after Edit|MultiEdit|Write|NotebookEdit
# Reads tool_input JSON from stdin to extract file_path
# Exit code 0 always — formatting should never block, just fix

set -uo pipefail

# Check if formatting is disabled
if [[ "${SNYDER_FORMAT_ON_EDIT:-true}" != "true" ]]; then
    exit 0
fi

# Read file path from stdin JSON (hook passes tool_input)
INPUT=$(cat)
# NotebookEdit uses notebook_path instead of file_path
FILE_PATH=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.filePath // .tool_input.notebook_path // .tool_input.notebookPath // empty' 2>/dev/null)

if [[ -z "${FILE_PATH:-}" ]]; then
    exit 0
fi

if [[ ! -f "$FILE_PATH" ]]; then
    exit 0
fi

EXT="${FILE_PATH##*.}"

case "$EXT" in
    py|ipynb)
        if command -v ruff &>/dev/null; then
            ruff format --quiet "$FILE_PATH" 2>/dev/null
        fi
        ;;
    go)
        if command -v gofumpt &>/dev/null; then
            gofumpt -w "$FILE_PATH" 2>/dev/null
        elif command -v gofmt &>/dev/null; then
            gofmt -w "$FILE_PATH" 2>/dev/null
        fi
        ;;
    rs)
        if command -v rustfmt &>/dev/null; then
            rustfmt --quiet "$FILE_PATH" 2>/dev/null
        fi
        ;;
    swift)
        if command -v swift-format &>/dev/null; then
            swift-format format -i "$FILE_PATH" 2>/dev/null
        elif command -v swiftformat &>/dev/null; then
            swiftformat --quiet "$FILE_PATH" 2>/dev/null
        fi
        ;;
esac

# Always exit 0 — formatting is best-effort, never blocks
exit 0
