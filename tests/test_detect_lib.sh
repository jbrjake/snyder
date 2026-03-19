#!/usr/bin/env bash
# Tests for scripts/_detect.sh shared library

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env
source "$SCRIPTS_DIR/_detect.sh"

echo "=== _detect.sh (shared library) ==="

# --- Python ---

echo ""
echo "Python detection:"

PY1="$TEST_TMPDIR/py_files"
mkdir -p "$PY1/src"
touch "$PY1/src/app.py"
if _has_python_files "$PY1"; then pass "has_python_files: .py file"; else fail "has_python_files: .py file"; fi
if _has_python_project "$PY1"; then pass "has_python_project: .py file (same as has_python_files)"; else fail "has_python_project: .py file"; fi

PY2="$TEST_TMPDIR/py_empty"
mkdir -p "$PY2"
if ! _has_python_files "$PY2"; then pass "has_python_files: empty dir returns false"; else fail "has_python_files: empty dir returns false"; fi
if ! _has_python_project "$PY2"; then pass "has_python_project: empty dir returns false"; else fail "has_python_project: empty dir returns false"; fi

# --- Go ---

echo ""
echo "Go detection:"

GO1="$TEST_TMPDIR/go_mod"
mkdir -p "$GO1"
echo "module test" > "$GO1/go.mod"
if _has_go_files "$GO1"; then pass "has_go_files: go.mod"; else fail "has_go_files: go.mod"; fi
if _has_go_project "$GO1"; then pass "has_go_project: go.mod"; else fail "has_go_project: go.mod"; fi

GO2="$TEST_TMPDIR/go_file_only"
mkdir -p "$GO2"
touch "$GO2/main.go"
if _has_go_files "$GO2"; then pass "has_go_files: .go file without go.mod"; else fail "has_go_files: .go without go.mod"; fi
if ! _has_go_project "$GO2"; then pass "has_go_project: false without go.mod"; else fail "has_go_project: should be false without go.mod"; fi

GO3="$TEST_TMPDIR/go_empty"
mkdir -p "$GO3"
if ! _has_go_files "$GO3"; then pass "has_go_files: empty dir returns false"; else fail "has_go_files: empty dir returns false"; fi

# --- Rust ---

echo ""
echo "Rust detection:"

RS1="$TEST_TMPDIR/rust_cargo"
mkdir -p "$RS1"
echo "[package]" > "$RS1/Cargo.toml"
if _has_rust_files "$RS1"; then pass "has_rust_files: Cargo.toml"; else fail "has_rust_files: Cargo.toml"; fi
if _has_rust_project "$RS1"; then pass "has_rust_project: Cargo.toml"; else fail "has_rust_project: Cargo.toml"; fi

RS2="$TEST_TMPDIR/rust_file_only"
mkdir -p "$RS2/src"
touch "$RS2/src/main.rs"
if _has_rust_files "$RS2"; then pass "has_rust_files: .rs file without Cargo.toml"; else fail "has_rust_files: .rs without Cargo.toml"; fi
if ! _has_rust_project "$RS2"; then pass "has_rust_project: false without Cargo.toml"; else fail "has_rust_project: should be false without Cargo.toml"; fi

# --- Swift ---

echo ""
echo "Swift detection:"

SW1="$TEST_TMPDIR/swift_pkg"
mkdir -p "$SW1"
echo "// swift-tools-version:5.9" > "$SW1/Package.swift"
if _has_swift_files "$SW1"; then pass "has_swift_files: Package.swift"; else fail "has_swift_files: Package.swift"; fi
if _has_swift_project "$SW1"; then pass "has_swift_project: Package.swift"; else fail "has_swift_project: Package.swift"; fi

SW2="$TEST_TMPDIR/swift_file_only"
mkdir -p "$SW2/Sources"
touch "$SW2/Sources/App.swift"
if _has_swift_files "$SW2"; then pass "has_swift_files: .swift file without Package.swift"; else fail "has_swift_files: .swift without Package.swift"; fi
if ! _has_swift_project "$SW2"; then pass "has_swift_project: false without any project marker"; else fail "has_swift_project: should be false without any project marker"; fi

# P2-013: Xcode projects should be detected as Swift projects
SW3="$TEST_TMPDIR/swift_xcode"
mkdir -p "$SW3/MyApp.xcodeproj"
if _has_swift_files "$SW3"; then pass "has_swift_files: .xcodeproj"; else fail "has_swift_files: .xcodeproj"; fi
if _has_swift_project "$SW3"; then pass "has_swift_project: .xcodeproj"; else fail "has_swift_project: .xcodeproj"; fi

SW4="$TEST_TMPDIR/swift_workspace"
mkdir -p "$SW4/MyApp.xcworkspace"
if _has_swift_files "$SW4"; then pass "has_swift_files: .xcworkspace"; else fail "has_swift_files: .xcworkspace"; fi
if _has_swift_project "$SW4"; then pass "has_swift_project: .xcworkspace"; else fail "has_swift_project: .xcworkspace"; fi

# --- Default directory ---

echo ""
echo "Default directory:"

DFLT="$TEST_TMPDIR/default_test"
mkdir -p "$DFLT"
touch "$DFLT/app.py"
# Test with no argument (should use ".")
(cd "$DFLT" && _has_python_files) && pass "default dir: uses . when no arg" || fail "default dir: uses . when no arg"

# --- Exclusion paths ---

echo ""
echo "Path exclusions:"

EX1="$TEST_TMPDIR/excl_venv"
mkdir -p "$EX1/venv/lib"
touch "$EX1/venv/lib/site.py"
if ! _has_python_files "$EX1"; then pass "excludes venv/ from Python detection"; else fail "excludes venv/ from Python detection"; fi

EX2="$TEST_TMPDIR/excl_vendor"
mkdir -p "$EX2/vendor"
touch "$EX2/vendor/dep.go"
if ! _has_go_files "$EX2"; then pass "excludes vendor/ from Go detection"; else fail "excludes vendor/ from Go detection"; fi

EX3="$TEST_TMPDIR/excl_target"
mkdir -p "$EX3/target/debug"
touch "$EX3/target/debug/build.rs"
if ! _has_rust_files "$EX3"; then pass "excludes target/ from Rust detection"; else fail "excludes target/ from Rust detection"; fi

EX4="$TEST_TMPDIR/excl_build"
mkdir -p "$EX4/.build/debug"
touch "$EX4/.build/debug/App.swift"
if ! _has_swift_files "$EX4"; then pass "excludes .build/ from Swift detection"; else fail "excludes .build/ from Swift detection"; fi

# --- Maxdepth boundary ---

echo ""
echo "Maxdepth boundary:"

DEEP="$TEST_TMPDIR/deep"
mkdir -p "$DEEP/a/b/c/d"
touch "$DEEP/a/b/c/d/deep.py"
if ! _has_python_files "$DEEP"; then pass "ignores .py at depth 4 (maxdepth 3)"; else fail "should not detect .py at depth 4"; fi

touch "$DEEP/a/b/ok.py"
if _has_python_files "$DEEP"; then pass "detects .py at depth 3"; else fail "should detect .py at depth 3"; fi

finish
