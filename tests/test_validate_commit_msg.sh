#!/usr/bin/env bash
# Tests for scripts/validate_commit_msg.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/validate_commit_msg.sh"

echo "=== validate_commit_msg.sh ==="

# --- Valid messages ---

echo ""
echo "Valid messages:"

echo "feat: add login flow" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "feat: add login flow"; else fail "feat: add login flow"; fi

echo "fix(auth): correct token refresh" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "fix(auth): correct token refresh"; else fail "fix(auth): correct token refresh"; fi

echo "docs: update README" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "docs: update README"; else fail "docs: update README"; fi

echo "refactor(api): simplify handler" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "refactor(api): simplify handler"; else fail "refactor(api): simplify handler"; fi

echo "test: add unit tests for parser" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "test: add unit tests"; else fail "test: add unit tests"; fi

echo "chore: bump dependencies" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "chore: bump dependencies"; else fail "chore: bump dependencies"; fi

echo "ci: add lint job" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "ci: add lint job"; else fail "ci: add lint job"; fi

echo "build: update go version" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "build: update go version"; else fail "build: update go version"; fi

echo "perf: optimize query" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "perf: optimize query"; else fail "perf: optimize query"; fi

echo "style: fix whitespace" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "style: fix whitespace"; else fail "style: fix whitespace"; fi

echo "revert: undo last change" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "revert: undo last change"; else fail "revert: undo last change"; fi

# --- Invalid messages ---

echo ""
echo "Invalid messages:"

echo "fixed stuff" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects 'fixed stuff'"; else fail "rejects 'fixed stuff'"; fi

echo "Updated the code" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects 'Updated the code'"; else fail "rejects 'Updated the code'"; fi

echo "WIP" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects 'WIP'"; else fail "rejects 'WIP'"; fi

echo "feat add login" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects missing colon 'feat add login'"; else fail "rejects missing colon"; fi

echo "" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects empty message"; else fail "rejects empty message"; fi

echo "feature: add login" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects invalid type 'feature'"; else fail "rejects invalid type 'feature'"; fi

# --- Line length ---

echo ""
echo "Line length:"

LONG_MSG="feat: this is an extremely long commit message that exceeds the maximum allowed subject line length limit"
echo "$LONG_MSG" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "rejects subject over 72 chars"; else fail "rejects subject over 72 chars"; fi

OUTPUT=$(echo "$LONG_MSG" | "$SCRIPT" 2>&1)
echo "$OUTPUT" | assert_contains "mentions 72 char limit" "72"
echo "$OUTPUT" | assert_contains "has Snyder voice" "Snyder"

# --- Snyder voice in rejection ---

echo ""
echo "Persona:"

OUTPUT=$(echo "broken message" | "$SCRIPT" 2>&1)
echo "$OUTPUT" | assert_contains "rejection shows expected format" "type(scope): description"
echo "$OUTPUT" | assert_contains "rejection lists valid types" "feat"
echo "$OUTPUT" | assert_contains "rejection has Snyder voice" "Snyder"

# --- Config gating ---

echo ""
echo "Configuration:"

OUTPUT=$(echo "whatever" | SNYDER_CONVENTIONAL_COMMITS=false "$SCRIPT" 2>&1)
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "SNYDER_CONVENTIONAL_COMMITS=false skips validation"; else fail "SNYDER_CONVENTIONAL_COMMITS=false" "exit $EXIT"; fi

# --- Argument input ---

echo ""
echo "Input modes:"

"$SCRIPT" "feat: via argument" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "accepts message as \$1 argument"; else fail "accepts message as argument"; fi

# --- Edge cases ---

echo ""
echo "Edge cases:"

# Multi-line body (only first line matters)
printf "feat: short subject\n\nThis is a longer body with details." | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "multi-line body accepted"; else fail "multi-line body"; fi

# Scope with hyphen
echo "fix(my-scope): something" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "scope with hyphen accepted"; else fail "scope with hyphen"; fi

# Scope with underscore
echo "feat(my_scope): something" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "scope with underscore accepted"; else fail "scope with underscore"; fi

# P11-D02: Scope with dot (monorepo convention)
echo "fix(api.v2): something" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "scope with dot accepted"; else fail "scope with dot"; fi

# P11-D02: Scope with slash (multi-module convention)
echo "feat(cmd/server): something" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "scope with slash accepted"; else fail "scope with slash"; fi

# Breaking change marker (BH-019)
echo "feat!: breaking change" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "feat!: breaking change accepted"; else fail "feat!: breaking change"; fi

echo "fix(api)!: remove endpoint" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "fix(api)!: scoped breaking change accepted"; else fail "fix(api)!: scoped breaking change"; fi

# Boundary: exactly 72 chars (should pass) and 73 chars (should fail)
MSG72="feat: $(printf 'x%.0s' {1..66})"  # "feat: " = 6 chars + 66 = 72
echo "$MSG72" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "exactly 72 chars accepted"; else fail "exactly 72 chars should pass"; fi

MSG73="feat: $(printf 'x%.0s' {1..67})"  # "feat: " = 6 chars + 67 = 73
echo "$MSG73" | "$SCRIPT" > /dev/null 2>&1
if [[ $? -eq 1 ]]; then pass "exactly 73 chars rejected"; else fail "exactly 73 chars should fail"; fi

finish
