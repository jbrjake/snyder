# Bug Hunter Summary — Passes 7-10

## Overview
- **Total findings:** 30 (4 HIGH, 15 MED, 9 LOW, 2 LOW-MED)
- **Fixed:** 30
- **Deferred:** 0
- **New tests added:** 26
- **Final suite:** 358 tests, 17 suites, 0 failures, 6 skipped
- **Commits:** 11
- **Convergence:** Passes 9-10 both clean

## Pass 7 Highlights (20 findings)

### HIGH
- **cp .env.example .env bypass:** _SENSITIVE_EXCLUDE checked the whole command, not the destination. `cp .env.example .env` was allowed because .env.example matched the exclude.

### MEDIUM
- **Multi-language fail-closed:** All 5 quality gate scripts used a single boolean — one language having tools masked others. Fixed to per-language counting across lint_project, type_check, run_tests, security_scan, check_coverage.
- **BSD mktemp:** Suffix after XXXXXX prevents randomization on macOS.
- **chmod 0777:** Octal prefix bypassed the 777 check.
- **Pattern sync:** .jks/.p12, bare secrets/.secrets missing from block_dangerous.sh.
- **Download-then-execute:** Only checked `&&`, not `;`. Missing `source`/`.` as execution methods.
- **swift.md:** Contradicted warnings_as_errors.md on Xcode build setting level.

## Pass 8 Highlights (10 findings)

### HIGH
- **rm -Rf (uppercase R):** POSIX canonical form on macOS not caught. Regex used `[a-z]` instead of `[a-zA-Z]`.
- **cp -v src .env:** Flags before source pushed destination out of the single `\S+` match.
- **Rust lint empty on macOS:** `grep "^warning\|^error"` used GNU BRE `\|` that BSD grep ignores silently.

### MEDIUM
- **sudo python3:** `(sudo\s+)?` only applied to sh variants due to alternation precedence.
- **curl --output:** Long-form flag not matched alongside -o.
- **tee -a .env.example:** False positive — exclude didn't handle flags.
- **.credentials.*:** Missing from block_sensitive_write.sh (same gap as .secrets.* fixed in pass 7).

## Systemic Patterns

**Pattern 1: macOS is primary but BSD tool differences persist**
Three findings (BSD grep `\|`, BSD mktemp suffix, uppercase `rm -R`) all stem from GNU vs BSD behavior. The codebase is now clean, but future contributors should test on macOS.

**Pattern 2: Regex alternation precedence creates subtle gaps**
The `sudo` fix (P8-003) and the exclude pattern regression (P8-002 vs P7-001) both involved ERE alternation not grouping as expected. Parenthesize all alternatives.

**Pattern 3: Defense-in-depth scripts drift independently**
block_dangerous.sh and block_sensitive_write.sh protect overlapping file sets with different techniques. Three findings (P7-003, P7-004, P8-F2) were sync gaps. Both are now aligned.

## Before/After

| Metric | Before (pass 7) | After (pass 10) |
|--------|-----------------|-----------------|
| Tests | 332 | 358 |
| block_dangerous.sh patterns | 13 | 16+ (rm -Rf, chmod 0777, .jks/.p12, secrets, sudo, --output, source/.) |
| block_sensitive_write.sh patterns | 4 categories | 4 categories + .secrets.* + .credentials.* |
| macOS bash 3.2 safe | Yes | Yes |
| macOS BSD grep safe | No (Rust lint) | Yes |
| Multi-language fail-closed | Broken (single boolean) | Fixed (per-language counting) |
| cp/mv with flags | Bypass | Blocked |
| rm -Rf (uppercase) | Bypass | Blocked |
| Download-then-execute | && only | && and ; with sudo, source, ., --output |
