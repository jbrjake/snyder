#!/usr/bin/env bash
# Tests for scripts/detect_languages.sh

source "$(dirname "${BASH_SOURCE[0]}")/test_helpers.sh"
setup_test_env

SCRIPT="$SCRIPTS_DIR/detect_languages.sh"

echo "=== detect_languages.sh ==="

# --- Empty directory ---

echo ""
echo "Empty directory:"

OUTPUT=$("$SCRIPT" "$TEST_TMPDIR" 2>&1)
EXIT=$?
if [[ "$EXIT" -eq 0 ]]; then pass "empty dir exits 0"; else fail "empty dir exits 0" "exit $EXIT"; fi
echo "$OUTPUT" | assert_contains "empty dir mentions no detection" "No Python, Go, Rust, or Swift"
echo "$OUTPUT" | assert_contains "empty dir has Snyder voice" "Snyder"

# --- Python detection ---

echo ""
echo "Python detection:"

PY_DIR="$TEST_TMPDIR/py_project"
mkdir -p "$PY_DIR/src"
touch "$PY_DIR/src/app.py"
OUTPUT=$("$SCRIPT" "$PY_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "detects Python from .py file" "python"

# P3-019: pyproject.toml alone (no .py files) no longer triggers Python detection
# — aligns detect_languages.sh with quality gate scripts. Python tools need .py files.
PY_DIR2="$TEST_TMPDIR/py_project2"
mkdir -p "$PY_DIR2"
echo '[project]' > "$PY_DIR2/pyproject.toml"
OUTPUT=$("$SCRIPT" "$PY_DIR2" 2>&1)
echo "$OUTPUT" | assert_not_contains "no Python from bare pyproject.toml" "python"

# But pyproject.toml WITH .py files still works
PY_DIR3="$TEST_TMPDIR/py_project3"
mkdir -p "$PY_DIR3"
echo '[project]' > "$PY_DIR3/pyproject.toml"
touch "$PY_DIR3/app.py"
OUTPUT=$("$SCRIPT" "$PY_DIR3" 2>&1)
echo "$OUTPUT" | assert_contains "detects Python from pyproject.toml + .py" "python"

# --- Go detection ---

echo ""
echo "Go detection:"

GO_DIR="$TEST_TMPDIR/go_project"
mkdir -p "$GO_DIR"
echo 'module example.com/test' > "$GO_DIR/go.mod"
OUTPUT=$("$SCRIPT" "$GO_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "detects Go from go.mod" '"go"'

GO_DIR2="$TEST_TMPDIR/go_project2"
mkdir -p "$GO_DIR2"
touch "$GO_DIR2/main.go"
OUTPUT=$("$SCRIPT" "$GO_DIR2" 2>&1)
echo "$OUTPUT" | assert_contains "detects Go from .go file (no go.mod)" '"go"'

# --- Rust detection ---

echo ""
echo "Rust detection:"

RS_DIR="$TEST_TMPDIR/rust_project"
mkdir -p "$RS_DIR"
echo '[package]' > "$RS_DIR/Cargo.toml"
OUTPUT=$("$SCRIPT" "$RS_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "detects Rust from Cargo.toml" "rust"

RS_DIR2="$TEST_TMPDIR/rust_project2"
mkdir -p "$RS_DIR2/src"
touch "$RS_DIR2/src/main.rs"
OUTPUT=$("$SCRIPT" "$RS_DIR2" 2>&1)
echo "$OUTPUT" | assert_contains "detects Rust from .rs file (no Cargo.toml)" "rust"

# --- Swift detection ---

echo ""
echo "Swift detection:"

SW_DIR="$TEST_TMPDIR/swift_project"
mkdir -p "$SW_DIR"
echo '// swift-tools-version:5.9' > "$SW_DIR/Package.swift"
OUTPUT=$("$SCRIPT" "$SW_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "detects Swift from Package.swift" "swift"

SW_DIR2="$TEST_TMPDIR/swift_project2"
mkdir -p "$SW_DIR2/Sources"
touch "$SW_DIR2/Sources/App.swift"
OUTPUT=$("$SCRIPT" "$SW_DIR2" 2>&1)
echo "$OUTPUT" | assert_contains "detects Swift from .swift file" "swift"

# --- Multi-language ---

echo ""
echo "Multi-language:"

MULTI_DIR="$TEST_TMPDIR/multi_project"
mkdir -p "$MULTI_DIR/src"
touch "$MULTI_DIR/src/app.py"
echo 'module example.com/test' > "$MULTI_DIR/go.mod"
touch "$MULTI_DIR/src/main.go"
OUTPUT=$("$SCRIPT" "$MULTI_DIR" 2>&1)
echo "$OUTPUT" | assert_contains "multi-lang detects Python" "python"
echo "$OUTPUT" | assert_contains "multi-lang detects Go" '"go"'

# --- JSON output ---

echo ""
echo "JSON output:"

JSON_DIR="$TEST_TMPDIR/json_project"
mkdir -p "$JSON_DIR"
touch "$JSON_DIR/app.py"
OUTPUT=$("$SCRIPT" "$JSON_DIR" 2>&1)
# Extract just the JSON line (last line)
JSON_LINE=$(echo "$OUTPUT" | tail -1)
echo "$JSON_LINE" | assert_valid_json "output includes valid JSON"
echo "$JSON_LINE" | assert_contains "JSON has languages key" "languages"
echo "$JSON_LINE" | assert_contains "JSON has tools key" "tools"

# --- Tool detection ---

echo ""
echo "Tool detection:"

OUTPUT=$("$SCRIPT" "$JSON_DIR" 2>&1)
if command -v jq &>/dev/null; then
    JSON_LINE=$(echo "$OUTPUT" | tail -1)
    TOOL_COUNT=$(echo "$JSON_LINE" | jq '.tools | length' 2>/dev/null || echo "0")
    if [[ "$TOOL_COUNT" -gt 0 ]]; then
        pass "detects at least one available tool"
    else
        skip "tool detection count" "no tools installed in this environment"
    fi
else
    skip "tool detection count" "jq not installed"
fi

finish
