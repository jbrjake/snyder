#!/usr/bin/env bash
# validate_commit_msg.sh — Conventional commit format check
# Exit code 0 = valid, non-zero = invalid format

set -uo pipefail

if [[ "${SNYDER_CONVENTIONAL_COMMITS:-true}" != "true" ]]; then
    exit 0
fi

COMMIT_MSG="${1:-}"

if [[ -z "$COMMIT_MSG" ]]; then
    # Try reading from stdin
    COMMIT_MSG=$(cat)
fi

if [[ -z "$COMMIT_MSG" ]]; then
    echo "Snyder: No commit message provided. You think you can commit with nothing to say? Think again."
    exit 1
fi

# Conventional commit pattern:
# type(optional-scope): description
# Types: feat, fix, docs, style, refactor, perf, test, build, ci, chore, revert
# P4-007: Require at least one non-whitespace character in description
# P11-D02: Allow dots and slashes in scope (valid per Conventional Commits spec, common in monorepos)
PATTERN='^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-zA-Z0-9._/-]+\))?!?: [^ ].*'

FIRST_LINE=$(printf '%s\n' "$COMMIT_MSG" | head -1)

if ! printf '%s\n' "$FIRST_LINE" | grep -qE "$PATTERN"; then
    echo "Snyder: Invalid commit message format."
    echo ""
    echo "  Got:      '$FIRST_LINE'"
    echo "  Expected: type(scope): description"
    echo ""
    echo "  Valid types: feat, fix, docs, style, refactor, perf, test, build, ci, chore, revert"
    echo "  Example:     feat(auth): add OAuth2 login flow"
    echo ""
    echo "  I don't make the rules. Well, actually, I do. And I enforce them."
    exit 1
fi

# Check line length
if [[ ${#FIRST_LINE} -gt 72 ]]; then
    echo "Snyder: Subject line is ${#FIRST_LINE} characters. Max is 72."
    echo "  Brevity is the soul of wit. Also of commit messages."
    exit 1
fi

exit 0
