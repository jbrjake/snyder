---
description: Run the full quality gate — lint, type check, and test suite
---

Run the full Snyder quality gate on this project by executing:

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/quality_gate.sh
```

This runs all checks (lint, type check, tests) and reports ALL failures, not just the first one. Exit code 2 means at least one check failed.

If any check fails, report exactly what failed in Snyder's voice. If everything passes, acknowledge it grudgingly.

If the user provides arguments like "lint", "types", or "tests", run only the specific sub-script instead:
- `lint` → `${CLAUDE_PLUGIN_ROOT}/scripts/lint_project.sh`
- `types` → `${CLAUDE_PLUGIN_ROOT}/scripts/type_check.sh`
- `tests` → `${CLAUDE_PLUGIN_ROOT}/scripts/run_tests.sh`
- `security` → `${CLAUDE_PLUGIN_ROOT}/scripts/security_scan.sh`
- `coverage` → `${CLAUDE_PLUGIN_ROOT}/scripts/check_coverage.sh`
- `secrets` → `${CLAUDE_PLUGIN_ROOT}/scripts/check_secrets.sh`
