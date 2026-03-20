#!/usr/bin/env bash
# Tests for scripts/generate_ci.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/generate_ci.sh"

echo "=== generate_ci.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir reports no languages" "No supported languages"
if [[ ! -f "$TEST_TMPDIR/.github/workflows/ci.yml" ]]; then
    pass "no workflow file created for empty dir"
else
    fail "no workflow file created for empty dir"
fi

# --- Python project ---

echo ""
echo "Python project:"

PY_DIR="$TEST_TMPDIR/py"
mkdir -p "$PY_DIR/src"
touch "$PY_DIR/src/app.py"
"$SCRIPT" "$PY_DIR" > /dev/null 2>&1
assert_file_exists "creates workflow file" "$PY_DIR/.github/workflows/ci.yml"

CI=$(cat "$PY_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_contains "has python-format job" "python-format"
echo "$CI" | assert_contains "has python-lint job" "python-lint"
echo "$CI" | assert_contains "has python-test job" "python-test"
echo "$CI" | assert_contains "has python-type-check job" "python-type-check"
echo "$CI" | assert_contains "has minimal permissions" "contents: read"
echo "$CI" | assert_contains "has concurrency control" "cancel-in-progress"

# --- Go project ---

echo ""
echo "Go project:"

GO_DIR="$TEST_TMPDIR/go"
mkdir -p "$GO_DIR"
echo 'module example.com/test' > "$GO_DIR/go.mod"
"$SCRIPT" "$GO_DIR" > /dev/null 2>&1
CI=$(cat "$GO_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_contains "has go-format job" "go-format"
echo "$CI" | assert_contains "has go-lint job" "go-lint"
echo "$CI" | assert_contains "has go-test job" "go-test"
echo "$CI" | assert_contains "has go-vet job" "go-vet"
echo "$CI" | assert_contains "has go-vulncheck job" "go-vulncheck"
echo "$CI" | assert_contains "go test uses -race" "-race"
echo "$CI" | assert_contains "gofumpt format check" "gofumpt"

# --- Rust project ---

echo ""
echo "Rust project:"

RS_DIR="$TEST_TMPDIR/rs"
mkdir -p "$RS_DIR"
echo '[package]' > "$RS_DIR/Cargo.toml"
"$SCRIPT" "$RS_DIR" > /dev/null 2>&1
CI=$(cat "$RS_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_contains "has rust-format job" "rust-format"
echo "$CI" | assert_contains "has rust-clippy job" "rust-clippy"
echo "$CI" | assert_contains "has rust-test job" "rust-test"
echo "$CI" | assert_contains "has rust-deny job" "rust-deny"
echo "$CI" | assert_contains "RUSTFLAGS -D warnings" "RUSTFLAGS"
echo "$CI" | assert_contains "clippy uses --all-targets --all-features" "--all-targets --all-features"
echo "$CI" | assert_contains "rust test uses --all-features" "cargo test --all-features"

# --- Swift project ---

echo ""
echo "Swift project:"

SW_DIR="$TEST_TMPDIR/sw"
mkdir -p "$SW_DIR"
echo '// swift-tools-version:5.9' > "$SW_DIR/Package.swift"
"$SCRIPT" "$SW_DIR" > /dev/null 2>&1
CI=$(cat "$SW_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_contains "has swift-build job" "swift-build"
echo "$CI" | assert_contains "has swift-test job" "swift-test"
echo "$CI" | assert_contains "has swift-lint job" "swift-lint"
echo "$CI" | assert_contains "swift uses macos-15" "macos-15"
echo "$CI" | assert_contains "warnings-as-errors flag" "warnings-as-errors"
echo "$CI" | assert_contains "strict concurrency" "strict-concurrency"
# P11-D01/D03: swift test now uses _SWIFT_BUILD_FLAGS + --parallel --enable-code-coverage
echo "$CI" | assert_contains "swift test has parallel" "swift test --parallel"
echo "$CI" | assert_contains "swift test has coverage" "enable-code-coverage"

# --- Coverage threshold ---

echo ""
echo "Coverage threshold:"

COV_DIR="$TEST_TMPDIR/cov"
mkdir -p "$COV_DIR/src"
touch "$COV_DIR/src/app.py"
SNYDER_COVERAGE_THRESHOLD=95 "$SCRIPT" "$COV_DIR" > /dev/null 2>&1
CI=$(cat "$COV_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_contains "custom threshold expanded at generation time" "cov-fail-under=95"
echo "$CI" | assert_not_contains "threshold placeholder not left in YAML" "COV_THRESHOLD_PLACEHOLDER"
echo "$CI" | assert_not_contains "shell variable not left in YAML" "SNYDER_COVERAGE_THRESHOLD"

# Default threshold
COV_DIR2="$TEST_TMPDIR/cov2"
mkdir -p "$COV_DIR2/src"
touch "$COV_DIR2/src/app.py"
"$SCRIPT" "$COV_DIR2" > /dev/null 2>&1
CI=$(cat "$COV_DIR2/.github/workflows/ci.yml")
echo "$CI" | assert_contains "default threshold is 80" "cov-fail-under=80"

# --- SHA pinning ---

echo ""
echo "SHA pinning:"

# Check that all actions are SHA-pinned (no bare @vX or @branch references)
ALL_DIR="$TEST_TMPDIR/all"
mkdir -p "$ALL_DIR/src"
touch "$ALL_DIR/src/app.py"
echo 'module example.com/test' > "$ALL_DIR/go.mod"
echo '[package]' > "$ALL_DIR/Cargo.toml"
echo '// swift-tools-version:5.9' > "$ALL_DIR/Package.swift"
"$SCRIPT" "$ALL_DIR" > /dev/null 2>&1
CI=$(cat "$ALL_DIR/.github/workflows/ci.yml")

# Every 'uses:' line should have an @ followed by a hex SHA (at least 40 chars)
UNPINNED=$(echo "$CI" | grep 'uses:' | grep -v '@[0-9a-f]\{40\}' || true)
if [[ -z "$UNPINNED" ]]; then
    pass "all actions are SHA-pinned"
else
    fail "all actions are SHA-pinned" "unpinned: $UNPINNED"
fi

# --- Security scan gating ---

echo ""
echo "Security scan config:"

SEC_DIR="$TEST_TMPDIR/sec"
mkdir -p "$SEC_DIR"
touch "$SEC_DIR/app.py"
SNYDER_SECURITY_SCAN=false "$SCRIPT" "$SEC_DIR" > /dev/null 2>&1
CI=$(cat "$SEC_DIR/.github/workflows/ci.yml")
echo "$CI" | assert_not_contains "SNYDER_SECURITY_SCAN=false omits secret-scan" "secret-scan"

SEC_DIR2="$TEST_TMPDIR/sec2"
mkdir -p "$SEC_DIR2"
touch "$SEC_DIR2/app.py"
"$SCRIPT" "$SEC_DIR2" > /dev/null 2>&1
CI=$(cat "$SEC_DIR2/.github/workflows/ci.yml")
echo "$CI" | assert_contains "default includes secret-scan" "secret-scan"

finish
