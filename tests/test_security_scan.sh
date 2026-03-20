#!/usr/bin/env bash
# Tests for scripts/security_scan.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/security_scan.sh"

echo "=== security_scan.sh ==="

# --- Config gating ---

echo ""
echo "Config gating:"

OUTPUT=$(SNYDER_SECURITY_SCAN=false "$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "SNYDER_SECURITY_SCAN=false exits 0"; else fail "SNYDER_SECURITY_SCAN=false exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "disabled message has persona" "Snyder"

# --- Empty directory (no languages) ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ $EXIT -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir has persona" "Snyder"

# --- Fail closed: language detected, no scanners ---

echo ""
echo "Fail closed (BH-001):"

# Create a Python project (detected via _has_python_project — works on loose .py files)
mkdir -p "$TEST_TMPDIR/py_project"
echo "x = 1" > "$TEST_TMPDIR/py_project/main.py"

# Run with PATH stripped to ensure no scanners are found
OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/py_project" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Python detected but no scanners"; else fail "fails closed when Python detected but no scanners" "exit $EXIT (expected non-zero)"; fi
echo "$OUTPUT" | assert_contains "fail-closed message mentions languages" "language(s)"
echo "$OUTPUT" | assert_contains "fail-closed message has persona" "Snyder"

# Go project (needs go.mod for _has_go_project)
mkdir -p "$TEST_TMPDIR/go_project"
echo "module example.com/test" > "$TEST_TMPDIR/go_project/go.mod"
echo "package main" > "$TEST_TMPDIR/go_project/main.go"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/go_project" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Go detected but no scanners"; else fail "fails closed when Go detected but no scanners" "exit $EXIT (expected non-zero)"; fi
# P11-T07: Assert output confirms fail-closed, not incidental failure
echo "$OUTPUT" | assert_contains "Go fail-closed message has persona" "Snyder"

# Rust project (needs Cargo.toml for _has_rust_project)
mkdir -p "$TEST_TMPDIR/rust_project/src"
echo '[package]
name = "test"
version = "0.1.0"' > "$TEST_TMPDIR/rust_project/Cargo.toml"
echo "fn main() {}" > "$TEST_TMPDIR/rust_project/src/main.rs"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/rust_project" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Rust detected but no scanners"; else fail "fails closed when Rust detected but no scanners" "exit $EXIT (expected non-zero)"; fi
echo "$OUTPUT" | assert_contains "Rust fail-closed message has persona" "Snyder"

# Swift project (needs Package.swift for _has_swift_project)
mkdir -p "$TEST_TMPDIR/swift_project"
echo '// swift-tools-version: 5.9' > "$TEST_TMPDIR/swift_project/Package.swift"
echo "print(1)" > "$TEST_TMPDIR/swift_project/main.swift"

OUTPUT=$(PATH=/usr/bin:/bin "$SCRIPT" "$TEST_TMPDIR/swift_project" 2>&1)
EXIT=$?
if [[ $EXIT -ne 0 ]]; then pass "fails closed when Swift detected but no scanners"; else fail "fails closed when Swift detected but no scanners" "exit $EXIT (expected non-zero)"; fi
echo "$OUTPUT" | assert_contains "Swift fail-closed message has persona" "Snyder"

finish
