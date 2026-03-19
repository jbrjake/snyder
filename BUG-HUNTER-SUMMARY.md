# Bug Hunter Summary

## Overview
- **Total findings:** 78 (24 pass 1 + 20 pass 2 + 34 pass 3)
- **Fixed:** 73 (all actionable items addressed)
- **Deferred:** 0
- **Tests added:** 129 new tests across 8 new test files
- **Final suite:** 310 tests, 17 suites, 0 failures
- **Files modified:** 20
- **Passes:** 3 audit passes, 3 fix rounds in pass 3

## Bug Categories

| Category | Count | Examples |
|----------|-------|---------|
| Fail-open violations | 12 | security_scan, run_tests, lint_project, type_check, check_coverage (Go/Swift/Python SKIP paths) |
| Security bypass | 14 | jq-missing fail-open, rm quoting, .env path prefix, curl zsh/python, sed -i, git clean, force-with-lease+force |
| Shell anti-patterns | 6 | $? after cmd substitution, echo vs printf, printf %b, python3 -c injection, bare python |
| Doc/implementation mismatch | 10 | Stale test counts, missing MultiEdit, SKILL.md scope, golangci-lint v2, periphery tap |
| Missing functionality | 4 | Breaking change marker, THRESHOLD validation, Go lint module context, download-then-execute |
| Exit code semantics | 2 | quality_gate exit 1 vs 2, hardcoded check count |
| Regression from fix | 5 | _has_python_project split, xcodeproj broke CI generation, --fast deprecated |
| Test coverage gaps | 9 | quality_gate exit 2, block_dangerous new patterns, check_coverage behavior |
| Resource management | 2 | Temp file leak, SIGPIPE in find|head |
| Local/CI divergence | 3 | SNYDER_STRICT_TYPES ignored in CI, Go/Rust/Swift coverage not enforced in CI |
| Detection divergence | 2 | detect_languages.sh Python manifests vs _detect.sh, /snyder:check vs quality_gate.sh |

## Systemic Patterns

**Pattern 1: Fail-open is the default failure mode** (12 instances across all 3 passes)
Every quality gate script defaulted to exit 0 when tools were missing, when coverage couldn't be parsed, or when prerequisites were absent. Pass 3 found additional SKIP-as-fail-open paths in check_coverage.sh that survived the pass 2 fixes. The entire security gate (block_dangerous.sh) was fail-open when jq was missing.

**Pattern 2: Regex-based blocking has enumerable bypasses** (14 instances across all 3 passes)
block_dangerous.sh was repeatedly found to miss quoting, path prefixes, shell variants, and two-step execution patterns. Each pass found new bypass vectors. The script provides useful defense-in-depth but is fundamentally limited by regex pattern matching.

**Pattern 3: Fixes create downstream regressions** (5 instances)
P2-013 (xcodeproj detection) broke CI generation. P3-018 (--fast flag) added a deprecated feature. P3-019 (detect divergence fix) required test updates. Each pass's fixes were the next pass's bugs.

**Pattern 4: Documentation drift follows code changes** (10 instances in pass 3)
Two passes of code fixes without corresponding doc updates created SKILL.md/CLAUDE.md/reference inconsistencies.

**Pattern 5: Local/CI divergence from configuration gaps** (3 instances)
generate_ci.sh didn't respect SNYDER_STRICT_TYPES, and coverage thresholds were only enforced in CI for Python.

## Before/After Metrics

| Metric | Before (pass 0) | After (pass 3) |
|--------|-----------------|-----------------|
| Test count | 181 | 310 |
| Test suites | 11 | 17 |
| Scripts with fail-closed logic | 1/5 | 5/5 |
| Scripts with dedicated tests | 10/15 | 15/15 |
| block_dangerous.sh test cases | 35 | 82 |
| block_dangerous.sh blocked patterns | 7 | 12 |
| quality_gate.sh exit code on fail | 1 (advisory) | 2 (blocking) |
| quality_gate.sh failure path tested | No | Yes |
| Commit msg breaking change support | No | Yes |
| macOS-portable relative paths | No | Yes |
| generate_ci.sh respects SNYDER_STRICT_TYPES | No | Yes |
| Xcode-only projects get valid CI | No | Skipped with message |
| jq-missing handled in PreToolUse hook | No | Exit 2 (fail-closed) |

## Pass 3 Highlights

### CRITICAL fixes
- **jq fail-closed:** block_dangerous.sh silently disabled ALL security protections when jq was missing (exit 0 on empty command). Now exits 2.
- **rm quoting bypass:** `rm -rf "/"` and `rm -rf '/'` bypassed the recursive delete check. Now strips quotes before target matching.

### HIGH fixes
- **Command injection:** lint_file.sh interpolated file paths into python3 -c, enabling code injection via single quotes. Replaced with pure bash.
- **.env path bypass:** `cp malicious.txt /home/user/.env` bypassed sensitive file protection. Now matches `.env` anywhere in path.
- **curl zsh/python:** `curl ... | zsh` and download-then-execute with python3/perl/ruby/node not caught. Extended pattern.
- **CI/local divergence:** SNYDER_STRICT_TYPES ignored by generate_ci.sh. SwiftPM CI generated for Xcode-only projects.

## Previously Deferred Items (now fixed)

All 5 deferred items have been addressed:

| Item | Fix |
|------|-----|
| NotebookEdit not hooked | Added to PostToolUse matcher; scripts extract notebook_path; .ipynb supported |
| No PreToolUse for Write/Edit to .env | New block_sensitive_write.sh with PreToolUse hook on Write/Edit/MultiEdit |
| Bash file creation bypasses format/lint | New post_bash_format.sh detects redirect patterns and formats targets |
| No SNYDER_QUALITY_GATE env var | Added SNYDER_QUALITY_GATE=false support to quality_gate.sh |
| trap clobbers EXIT | Replaced with additive _CLEANUP_FILES array pattern |

## Recommendations
1. Consider adding shellcheck to CI to catch shell anti-patterns automatically
2. The fail-closed pattern should be extracted into a shared helper
3. block_dangerous.sh would benefit from AST parsing instead of regex
4. Run doc audit after every code change batch
5. Consider a PreToolUse hook for Write/Edit targeting .env files
