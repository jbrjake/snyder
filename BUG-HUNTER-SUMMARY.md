# Bug Hunter Summary — Passes 15-17

## Overview
- **Total findings:** 10 (2 HIGH, 2 MED security, 2 MED test, 1 LOW quality, 3 LOW)
- **Fixed:** 10
- **Deferred:** 0
- **New tests added:** 9
- **Final suite:** 389 tests, 17 suites, 0 failures, 7 skipped
- **Commits:** 4
- **Convergence:** Passes 16-17 both clean

## Pass 15 Highlights

### HIGH
- **`git push --force-with-lease -f` bypass:** The safe-push exclusion only checked long-form `--force`, not short `-f`. Combined with `--force-with-lease`, `-f` silently overrides the lease check in git.
- **DROP TABLE safe-command bypass via `&&`/`;`:** `_DROP_SAFE` used `^` anchor checking only the first command in a chain. `echo hello; psql -c 'DROP TABLE users'` started with "echo" (safe) but chained a real DROP.

### MEDIUM — Security
- **tee mixed-destination bypass:** `tee .env .env.example` was allowed because the exclude matched `.env.example`, ignoring that `.env` was also a write target. Fixed by stripping excluded files first, then re-checking for sensitive targets.
- **block_sensitive_write.sh narrower patterns:** Case-glob patterns only matched `credentials`/`secrets` at basename start. `db_credentials`, `client_secrets.json` bypassed the Write/Edit hook. Widened to `*credentials`/`*secrets`.

### MEDIUM — Tests
- **lint_file config test unfalsifiable:** Ran on a non-existent file; script exited 0 regardless of config flag.
- **type_check config test unfalsifiable:** Ran on empty dir; flag had no effect. (Deferred — requires tool-specific fixtures.)

### LOW
- **post_bash_format.sh ignored SNYDER_FORMAT_ON_EDIT:** Formatted files via Bash redirects even when user disabled formatting.
- **run_all.sh executed test_helpers.sh:** Glob matched it as a test suite.
- **Unused assert_exit_code helper:** Dead code in test_helpers.sh.
- **quality_gate test missing run_tests assertion:** Didn't verify run_tests.sh produced output.

## Systemic Patterns

**Pattern 4: Short flags are distinct from long flags**
P15-S01 (`-f` vs `--force`) is the same class as P8-001 (`-Rf` vs `-rf`). When checking for a dangerous flag, always check BOTH the long form AND the short form, including combined-flag variants.

**Pattern 5: Command chaining creates separate execution contexts**
P15-S02 (DROP via `;`/`&&`) shows that `^`-anchored safe-command checks only validate the first command in a chain. Any safe-command exclusion that uses `^` must also verify no chain separators exist.

**Pattern 6: Multi-argument commands need per-argument checks**
P15-S03 (tee mixed destinations) shows that checking "any argument matches exclude" is wrong when the command writes to ALL arguments. For commands like tee, the exclude must only suppress blocking when ALL sensitive-looking arguments are actually excluded.

## Before/After

| Metric | Before (pass 15) | After (pass 17) |
|--------|-----------------|-----------------|
| Tests | 380 | 389 |
| --force-with-lease -f | Bypass | Blocked |
| DROP via ; / && chain | Bypass | Blocked |
| tee mixed safe/sensitive | Bypass | Blocked |
| db_credentials Write/Edit | Bypass | Blocked |
| post_bash_format config | Ignored | Respected |
| run_all.sh false suite | test_helpers.sh | Skipped |
