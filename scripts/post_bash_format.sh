#!/usr/bin/env bash
# post_bash_format.sh — PostToolUse hook for Bash tool
# Detects file-creation patterns in Bash commands and runs format/lint
# on the target file if it has a supported extension.
# Exit code 0 always — best-effort, never blocks.

set -uo pipefail

INPUT=$(cat)

COMMAND=$(printf '%s\n' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)

# P15-Q01: Respect SNYDER_FORMAT_ON_EDIT (consistent with format_file.sh)
if [[ "${SNYDER_FORMAT_ON_EDIT:-true}" != "true" ]] || [[ -z "$COMMAND" ]]; then
    exit 0
fi

# Extract file paths from common file-creation patterns:
#   > file.py, >> file.py, cat > file.py, tee file.py,
#   cat << 'EOF' > file.py, echo "..." > file.py
# We look for redirect targets and tee targets with supported extensions.
TARGET=""

# Match redirect patterns: anything > file.ext or >> file.ext
# Extract the last redirect target
# Use POSIX-compatible sed (no \s, \+, \?) for macOS BSD sed compatibility
if printf '%s\n' "$COMMAND" | grep -qE '>>?[[:space:]]*[^[:space:]]+\.(py|go|rs|swift|ipynb)\b'; then
    TARGET=$(printf '%s\n' "$COMMAND" | grep -oE '>>?[[:space:]]*[^[:space:]]+\.(py|go|rs|swift|ipynb)\b' | tail -1)
    # Strip leading >>, >, and whitespace using bash parameter expansion
    TARGET="${TARGET#>>}"
    TARGET="${TARGET#>}"
    TARGET="${TARGET#"${TARGET%%[! ]*}"}"
fi

# Match tee patterns: tee file.ext or tee -a file.ext
if [[ -z "$TARGET" ]] && printf '%s\n' "$COMMAND" | grep -qE 'tee[[:space:]]+(-a[[:space:]]+)?[^[:space:]]+\.(py|go|rs|swift|ipynb)\b'; then
    # Extract the last argument to tee that has a supported extension
    TARGET=$(printf '%s\n' "$COMMAND" | grep -oE '[^[:space:]]+\.(py|go|rs|swift|ipynb)\b' | tail -1)
fi

if [[ -z "$TARGET" ]] || [[ ! -f "$TARGET" ]]; then
    exit 0
fi

EXT="${TARGET##*.}"

# Format the file
case "$EXT" in
    py|ipynb)
        command -v ruff &>/dev/null && ruff format --quiet "$TARGET" 2>/dev/null
        ;;
    go)
        if command -v gofumpt &>/dev/null; then
            gofumpt -w "$TARGET" 2>/dev/null
        elif command -v gofmt &>/dev/null; then
            gofmt -w "$TARGET" 2>/dev/null
        fi
        ;;
    rs)
        command -v rustfmt &>/dev/null && rustfmt --quiet "$TARGET" 2>/dev/null
        ;;
    swift)
        if command -v swift-format &>/dev/null; then
            swift-format format -i "$TARGET" 2>/dev/null
        elif command -v swiftformat &>/dev/null; then
            swiftformat --quiet "$TARGET" 2>/dev/null
        fi
        ;;
esac

exit 0
