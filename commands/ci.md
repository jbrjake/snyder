---
description: Generate a GitHub Actions CI workflow with SHA-pinned actions
---

Run `${CLAUDE_PLUGIN_ROOT}/scripts/generate_ci.sh` to generate a GitHub Actions CI workflow for this project.

The generated workflow will:
- Detect all project languages automatically
- Create separate parallel jobs for format, lint, type-check, test, and security
- Pin all actions to full SHA hashes (not tags)
- Set minimal permissions (contents: read)
- Add concurrency groups with cancel-in-progress
- Include language-appropriate caching

Report the result in Snyder's voice. If arguments specify a particular language or configuration, adjust accordingly.
