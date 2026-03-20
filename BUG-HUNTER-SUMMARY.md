# Bug Hunter Summary — Passes 4-6

## Overview
- **Total findings:** 26 (25 pass 4 + 1 pass 5)
- **Fixed:** 26
- **Deferred:** 0
- **Tests added:** 22 new tests
- **Final suite:** 332 tests, 17 suites, 0 failures
- **Commits:** 8

## Pass 4 Highlights

### CRITICAL
- **macOS sed:** post_bash_format.sh used GNU-only sed (\s, \+, \?) that silently fails on macOS BSD sed. The entire Bash-redirect formatting feature was a no-op on the primary platform.

### HIGH
- **bash 3.2 crash:** check_coverage.sh empty array expansion crashed with "unbound variable" on macOS stock bash 3.2.
- **NotebookEdit gap:** block_sensitive_write.sh handled notebook_path but the hook never routed NotebookEdit events to it.
- **Case-insensitive bypass:** Writing to `.ENV` or `CREDENTIALS` bypassed all case-sensitive pattern matching on macOS APFS.
- **Multiline bypass:** All block_dangerous.sh patterns operated line-by-line. Splitting dangerous commands across newlines evaded every check.
- **Pattern divergence:** block_dangerous.sh and block_sensitive_write.sh protected different sensitive file sets. Private keys blocked for Write but not for Bash.

## Systemic Patterns

**Pattern 1: macOS is primary but untested on stock bash 3.2**
Both new scripts from pass 3 had macOS-specific failures. check_coverage.sh's trap crashed on bash 3.2 empty arrays. post_bash_format.sh's sed was GNU-only.

**Pattern 2: Defense duplication without synchronization**
Two scripts protect sensitive files with different pattern sets. When one is updated, the other drifts. Solved by syncing patterns and adding .env.example exclusion to both.

**Pattern 3: Line-by-line grep defeats multiline commands**
Claude's Bash tool sends multiline commands as JSON with \n. Solved by collapsing newlines to spaces before pattern matching.

## Before/After

| Metric | Before (pass 4) | After (pass 6) |
|--------|-----------------|-----------------|
| Tests | 310 | 332 |
| block_dangerous.sh patterns | 12 | 13 (+ multiline, case-insensitive, key files) |
| block_sensitive_write.sh patterns | 4 categories | 4 categories + case-insensitive + .env.example exclusion |
| macOS bash 3.2 safe | No | Yes |
| macOS BSD sed safe | No | Yes |
| xcodeproj false failures | Yes | Skipped with message |
| Multiline bypass | Open | Collapsed to single line |
| /snyder:check sub-options | 3 | 6 (+ security, coverage, secrets) |
