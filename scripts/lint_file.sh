#!/usr/bin/env bash
# lint_file.sh — Lint a single file and return findings as additionalContext
# Called by PostToolUse hook after Edit|MultiEdit|Write|NotebookEdit
# Returns lint findings via stdout JSON so Claude sees them in the same turn
# Does NOT use exit code 2 — findings inform, they don't block

set -uo pipefail

# Check if linting is disabled
if [[ "${SNYDER_LINT_ON_EDIT:-true}" != "true" ]]; then
    exit 0
fi

# Read file path from stdin JSON
INPUT=$(cat)
# NotebookEdit uses notebook_path instead of file_path
FILE_PATH=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.filePath // .tool_input.notebook_path // .tool_input.notebookPath // empty' 2>/dev/null)

if [[ -z "${FILE_PATH:-}" ]]; then
    exit 0
fi

if [[ ! -f "$FILE_PATH" ]]; then
    exit 0
fi

# P7-010: Resolve relative paths to absolute — dirname walk-up loops infinite on "."
case "$FILE_PATH" in
    /*) ;; # already absolute
    *) FILE_PATH="$(cd "$(dirname "$FILE_PATH")" && pwd)/$(basename "$FILE_PATH")" ;;
esac

EXT="${FILE_PATH##*.}"
FINDINGS=""

case "$EXT" in
    py|ipynb)
        if command -v ruff &>/dev/null; then
            FINDINGS=$(ruff check --output-format=text "$FILE_PATH" 2>/dev/null || true)
        fi
        ;;
    go)
        if command -v golangci-lint &>/dev/null; then
            # Walk up to find go.mod (module root), like the Rust section does for Cargo.toml
            GO_ROOT=$(dirname "$FILE_PATH")
            while [[ "$GO_ROOT" != "/" ]]; do
                if [[ -f "$GO_ROOT/go.mod" ]]; then
                    break
                fi
                GO_ROOT=$(dirname "$GO_ROOT")
            done
            if [[ -f "$GO_ROOT/go.mod" ]]; then
                # R2-009: Pure bash relative path — no python3 dependency, handles subdirs
                REL_PATH="${FILE_PATH#"$GO_ROOT"/}"
                # golangci-lint v2 removed --fast; rely on incremental analysis for speed
                FINDINGS=$(cd "$GO_ROOT" && golangci-lint run "$REL_PATH" 2>/dev/null || true)
            else
                DIR=$(dirname "$FILE_PATH")
                FINDINGS=$(cd "$DIR" && golangci-lint run "$(basename "$FILE_PATH")" 2>/dev/null || true)
            fi
        fi
        ;;
    rs)
        if command -v cargo &>/dev/null; then
            # Clippy runs project-wide but incremental compilation makes it fast
            PROJECT_DIR="$FILE_PATH"
            while [[ "$PROJECT_DIR" != "/" ]]; do
                PROJECT_DIR=$(dirname "$PROJECT_DIR")
                if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
                    break
                fi
            done
            if [[ -f "$PROJECT_DIR/Cargo.toml" ]]; then
                # P8-004: Use grep -E — BSD grep (macOS) doesn't support BRE \| alternation
                FINDINGS=$(cd "$PROJECT_DIR" && cargo clippy --message-format=short 2>&1 | grep -E "^warning|^error" || true)
            fi
        fi
        ;;
    swift)
        if command -v swiftlint &>/dev/null; then
            FINDINGS=$(swiftlint lint --path "$FILE_PATH" --quiet 2>/dev/null || true)
        fi
        ;;
esac

if [[ -n "$FINDINGS" ]]; then
    # Truncate if too long to avoid flooding context
    if [[ ${#FINDINGS} -gt 2000 ]]; then
        FINDINGS="${FINDINGS:0:2000}... (truncated — run full lint for details)"
    fi
    # Build valid JSON using jq to handle all escaping
    printf '%s\n' "$FINDINGS" | jq -Rs --arg file "$FILE_PATH" \
        '{ additionalContext: "Snyder found lint violations in \($file):\n\(.)" }'
fi

exit 0
