# Bug Hunter Summary — Passes 11-14

## Overview
- **Total findings:** 24 (1 HIGH, 10 MED, 13 LOW)
- **Fixed:** 24
- **Deferred:** 0
- **New tests added:** 22
- **Final suite:** 380 tests, 17 suites, 0 failures, 7 skipped
- **Commits:** 6
- **Convergence:** Passes 13-14 both clean

## Pass 11 Highlights (18 findings)

### HIGH
- **wget `-O` download-then-execute bypass:** `-O\S+` required non-whitespace immediately after `-O`, but `wget -O /tmp/f` has a space. The most common wget download syntax was unblocked.

### MEDIUM — Security
- **.env.example/ directory path bypass:** Sensitive file exclude checked substring, not final path component. `echo secret > .env.example/.env` passed.
- **chmod 00777 double-zero octal:** `0?` allowed only one zero prefix; `chmod 00777` bypassed.
- **exec/eval missing from _EXEC_PAT:** Download-then-exec and download-then-eval not caught.

### MEDIUM — Quality Gate
- **--cov guarded by wrong condition:** `command -v coverage` checked the CLI, but `--cov` requires `pytest-cov`. False failures when coverage installed without pytest-cov.
- **Go empty cover profile fail-open:** No else clause when cover profile was empty — silently passed.
- **gofumpt error swallowing:** `|| true` coerced all errors to exit 0 — fail-open.

### MEDIUM — Docs/CI
- **swift-test CI missing strict concurrency:** Hardcoded flags instead of using `_SWIFT_BUILD_FLAGS`.
- **Commit scope regex too restrictive:** `[a-zA-Z0-9_-]` rejected dots and slashes valid per Conventional Commits spec.

## Pass 12 Highlights (6 findings)

### MEDIUM
- **sed -i.bak bypass:** BSD backup suffix glued to `-i` (no space) defeated the `\s+` pattern.

### LOW
- **tee .env.example false positive:** Exclude required 1+ preceding tokens; bare `tee .env.example` had none.
- **Reference docs cancel-in-progress:** Only protected `main`, not `master`.
- **swift-test CI missing cache:** Cold builds on expensive macOS runners.
- **github_actions.md swift test bare:** Missing --parallel, --enable-code-coverage, -Xswiftc flags.
- **quality_gate lint assertion:** "verdict" appeared in gate's own output, not uniquely lint's.

## Systemic Patterns

**Pattern 1: sed on macOS is a different beast**
P12-S01 (sed -i.bak) joins P7-009 (BSD mktemp), P8-001 (rm -Rf), P8-003 (BSD grep) as another BSD vs GNU divergence. The `-i` flag behavior is the most notorious difference. Future patterns should always account for BSD sed's backup-extension-as-suffix idiom.

**Pattern 2: Exclude patterns must be anchored to the right component**
P11-S02 (.env.example/ directory) and P12-S02 (tee zero-arg exclude) both stem from exclude patterns matching the wrong part of the input. Defense: always extract or anchor to the final path component when checking excludes.

**Pattern 3: Quality gate scripts need explicit else clauses**
P11-Q02 (Go empty profile) and P11-Q03 (gofumpt errors) both fell through if/elif chains silently. The pattern: every branch in a detection/verification pipeline needs an explicit else that either increments FAILURES or logs a SKIP.

## Before/After

| Metric | Before (pass 11) | After (pass 14) |
|--------|-----------------|-----------------|
| Tests | 358 | 380 |
| block_dangerous.sh patterns | 16+ | 16+ (sed -i.bak, exec, eval, chmod 00777 multi-zero) |
| wget -O download-then-execute | Bypass | Blocked |
| sed -i.bak sensitive files | Bypass | Blocked |
| .env.example/ dir path | Bypass | Blocked |
| Go empty cover profile | Fail-open | Fail-closed |
| gofumpt errors | Swallowed | Fail-closed |
| pytest --cov injection | False failures | Correct (checks pytest_cov) |
| Swift CI test job | No cache, no strict concurrency | Cached, parallel, strict |
| Commit scope dots/slashes | Rejected | Accepted |
| cancel-in-progress | main only | main + master |
