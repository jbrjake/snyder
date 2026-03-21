# Bug Hunter Summary — Passes 18-21

## Overview
- **Total findings:** 9 (7 security, 1 cosmetic, 1 doc)
- **Fixed:** 9
- **Deferred:** 0
- **New tests added:** 15
- **Final suite:** 404 tests, 17 suites, 0 failures, 7 skipped
- **Commits:** 5
- **Convergence:** Passes 20-21 both clean

## Pass 18 Highlights

### Security — New Blocking Patterns
- **`git push origin +main` (refspec force push):** The `+` prefix on a refspec is an independent force-push mechanism in git, completely separate from `--force`/`-f`.
- **`curl URL > file && bash file`:** Shell redirect download-then-execute — the most common real-world pattern, missed by the -o/--output check.
- **`wget URL && bash file`:** wget without `-O` saves to a default filename.
- **`base64 -d | bash`:** Encoded content piped to shell evades all pattern checks.
- **`chmod a+rwx` / `a=rwx`:** Symbolic mode equivalent to `chmod 777`.
- **`find / -delete`:** Recursive deletion on dangerous targets without using `rm`.
- **`rm -v -rf /`:** Preceding flags before `-rf` broke the first-flag-cluster pattern.

### Pass 19
- **`git push -u origin +main`:** +refspec pattern only consumed one token between push and +; needed `(\S+\s+)+` for flags.

## Systemic Patterns

**Pattern 7: Alternative syntaxes for the same operation**
`git push +refspec` (P18-S01), `chmod a+rwx` (P18-S05), `find -delete` (P18-S06), and `curl >` redirect (P18-S02) all perform operations already blocked for their canonical syntax. Each tool has multiple ways to achieve the same result.

**Pattern 8: Greedy first-match breaks on preceding tokens**
P18-002 (rm -v -rf) and P19-001 (+refspec with flags) both broke because patterns matched the first token after a keyword. Defense: use `(\S+\s+)*` or `(\S+\s+)+` to skip optional preceding tokens.

## Before/After

| Metric | Before (pass 18) | After (pass 21) |
|--------|-----------------|-----------------|
| Tests | 389 | 404 |
| git push +refspec | Bypass | Blocked |
| curl > file && exec | Bypass | Blocked |
| wget (no -O) && exec | Bypass | Blocked |
| base64 -d pipe to shell | Bypass | Blocked |
| chmod a+rwx / a=rwx | Bypass | Blocked |
| find / -delete | Bypass | Blocked |
| rm -v -rf / | Bypass | Blocked |
