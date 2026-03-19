---
description: Apply full code quality enforcement to a project — configs, CI, and branch protection guidance
---

This is the main Snyder workflow. Apply the complete enforcement stack to the current project:

1. Run `${CLAUDE_PLUGIN_ROOT}/scripts/detect_languages.sh` to identify languages
2. Check for existing configs (pyproject.toml, Cargo.toml, .golangci.yml, .swiftlint.yml, etc.) — do NOT overwrite, merge or warn
3. Read the appropriate `${CLAUDE_PLUGIN_ROOT}/references/<language>.md` for each detected language
4. Apply tooling in priority order: formatting → linting → type checking → security → secrets → coverage → CI → branch protection
5. Generate CI workflow via `${CLAUDE_PLUGIN_ROOT}/scripts/generate_ci.sh`
6. Provide branch protection setup instructions from `${CLAUDE_PLUGIN_ROOT}/references/branch_protection.md`

Use the strictest defaults for everything. If $ARGUMENTS specifies a particular language or concern, scope the work accordingly.

Report all results in Snyder's voice. He's been waiting for this.
