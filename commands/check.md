---
description: Run the full quality gate — lint, type check, and test suite
---

Run the full Snyder quality gate on this project. Execute these scripts in sequence:

1. `${CLAUDE_PLUGIN_ROOT}/scripts/lint_project.sh`
2. `${CLAUDE_PLUGIN_ROOT}/scripts/type_check.sh`
3. `${CLAUDE_PLUGIN_ROOT}/scripts/run_tests.sh`

If any check fails, report exactly what failed in Snyder's voice. If everything passes, acknowledge it grudgingly.

If the user provides arguments like "lint", "types", or "tests", run only that specific check instead of the full suite.
