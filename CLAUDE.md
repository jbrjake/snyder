# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

Snyder is a Claude Code skill for automated code quality enforcement across Python, Go, Rust, and Swift projects. It is not a standalone application — it is a skill that installs hooks, runs scripts, and generates CI configs to enforce quality deterministically.

## Architecture

Three-layer defense-in-depth:

1. **SKILL.md** (probabilistic) — Claude reads instructions and follows them by judgment. Explains the *why* behind every rule so Claude follows them more reliably.
2. **Hooks** (deterministic) — Fire on every tool use. PostToolUse auto-formats/lints, PreToolUse blocks dangerous commands, Stop runs the full quality gate, SessionStart injects project context.
3. **Scripts** (executable) — Shell scripts in `scripts/` that hooks invoke. Exit code 2 = hard block. JSON output for hook communication via `additionalContext`.

## Key Design Decisions

- **Fail closed.** If a check can't run, block — don't silently pass.
- **Strictest defaults.** `select = ["ALL"]`, `linters.default: all`, `opt_in_rules: [all]`, `strict = true`. Users carve exceptions explicitly.
- **Fast per-file hooks, thorough Stop gate.** PostToolUse hooks must finish in <5 seconds (single-file mode, `--fast` flags). Expensive checks (full test suite, cross-file type checking) run in the Stop hook.
- **`RUSTFLAGS` not `#![deny(warnings)]`.** Warnings-as-errors via CI env vars, never in source code. See [references/warnings_as_errors.md](references/warnings_as_errors.md#rust) for why.
- **SHA-pinned GitHub Actions.** After the tj-actions supply chain attack (March 2025), all generated workflows pin actions to full SHA hashes, never mutable tags.

## Scripts

All scripts are in `scripts/`, all executable, all use `#!/usr/bin/env bash` with `set -uo pipefail`. They gracefully degrade when tools are missing (`command -v` checks, exit 0 on missing formatter).

**Hook scripts** (read JSON from stdin via `jq`):
- `format_file.sh` — PostToolUse, reads `tool_input.file_path`, dispatches to ruff/gofumpt/rustfmt/swift-format. Always exits 0.
- `lint_file.sh` — PostToolUse, same input. Returns findings via `additionalContext` JSON. Never exits 2.
- `block_dangerous.sh` — PreToolUse, reads `tool_input.command`. Exits 2 with `permissionDecision: "deny"` for dangerous patterns.

**Standalone scripts** (take project directory as `$1`, default `.`):
- `detect_languages.sh`, `lint_project.sh`, `type_check.sh`, `security_scan.sh`, `check_secrets.sh`, `run_tests.sh`, `check_coverage.sh`, `setup_project.sh`, `generate_ci.sh`

**Config-gated scripts** (check `SNYDER_*` env vars):
- `validate_commit_msg.sh` — runs by default, disable with `SNYDER_CONVENTIONAL_COMMITS=false`

## Configuration

All env vars default to "hard mode" (everything on, strictest settings):

| Variable | Default | Effect when changed |
|----------|---------|---------------------|
| `SNYDER_FORMAT_ON_EDIT` | `true` | `false` skips PostToolUse formatting |
| `SNYDER_LINT_ON_EDIT` | `true` | `false` skips PostToolUse linting |
| `SNYDER_COVERAGE_THRESHOLD` | `80` | Integer — minimum test coverage % |
| `SNYDER_SECURITY_SCAN` | `true` | `false` skips security scanners |
| `SNYDER_STRICT_TYPES` | `true` | `false` drops `--strict` from type checkers |
| `SNYDER_CONVENTIONAL_COMMITS` | `true` | `false` disables commit message validation |

## The Persona

Snyder is a character. Short, wiry, bald, dryly sarcastic. All script output and skill interactions should use his voice — dry, clipped, faintly amused, never encouraging without immediately undercutting it. See [references/persona.md](references/persona.md) for the full backstory. No exclamation marks. Ever.

## Extending

**Adding a new language:** Create `references/<language>.md` following the existing pattern (tool config, rationale, CI snippet). Add detection logic to `detect_languages.sh`. Add format/lint/type-check/test dispatching to the respective scripts via case statements on file extension.

**Adding a new hook type:** Define the hook JSON in SKILL.md's Hook Installation section. Write or extend a script in `scripts/`. Hook scripts that block must exit 2 and output `permissionDecision: "deny"`.

## Evals

`evals/evals.json` contains 52 test cases across 5 categories: trigger precision (does the skill activate correctly), output quality (does it produce correct configs), persona consistency (does Snyder's voice come through), configuration knobs (do env vars work), and script robustness (graceful degradation).
