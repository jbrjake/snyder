# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

Snyder is a Claude Code **plugin** for automated code quality enforcement across Python, Go, Rust, and Swift projects. It bundles an Agent Skill, hooks, slash commands, and scripts into a single distributable unit.

## Plugin structure

```
snyder/
├── .claude-plugin/plugin.json    # Plugin manifest
├── skills/snyder/SKILL.md        # Agent Skill (auto-invoked by Claude based on context)
├── commands/                     # Slash commands (/snyder:setup, /snyder:check, /snyder:ci, /snyder:harden)
├── hooks/hooks.json              # PostToolUse, PreToolUse, Stop, SessionStart hooks
├── scripts/                      # 17 shell scripts invoked by hooks and commands
│   └── _detect.sh                # Shared language detection functions (sourced by other scripts)
├── references/                   # Per-language config docs + persona
├── assets/                       # Template configs (pre-commit, codecov, dependabot)
├── tests/                        # 410+ shell-based tests for script verification
│   └── run_all.sh                # Test runner
└── evals/evals.json              # 60 eval test cases
```

## Architecture

Three-layer defense-in-depth:

1. **skills/snyder/SKILL.md** (probabilistic) — Claude reads instructions and follows them by judgment. Explains the *why* behind every rule so Claude follows them more reliably.
2. **hooks/hooks.json** (deterministic) — Fire on every tool use. PostToolUse auto-formats/lints, PreToolUse blocks dangerous commands, Stop runs the full quality gate, SessionStart injects project context. Uses `${CLAUDE_PLUGIN_ROOT}` to reference scripts.
3. **scripts/** (executable) — Shell scripts that hooks invoke. Exit code 2 = hard block. JSON output for hook communication via `additionalContext`.

## Key Design Decisions

- **Fail closed.** If a check can't run, block — don't silently pass.
- **Strictest defaults.** `select = ["ALL"]`, `linters.default: all`, `opt_in_rules: [all]`, `strict = true`. Users carve exceptions explicitly.
- **Fast per-file hooks, thorough Stop gate.** PostToolUse hooks must finish in <5 seconds (single-file mode, incremental analysis). Expensive checks (full test suite, cross-file type checking) run in the Stop hook.
- **`RUSTFLAGS` not `#![deny(warnings)]`.** Warnings-as-errors via CI env vars, never in source code. See [references/warnings_as_errors.md](references/warnings_as_errors.md#rust) for why.
- **SHA-pinned GitHub Actions.** After the tj-actions supply chain attack (March 2025), all generated workflows pin actions to full SHA hashes, never mutable tags.

## Scripts

All executable scripts use `#!/usr/bin/env bash` with `set -uo pipefail`. `_detect.sh` is sourced (not executed) and inherits the caller's shell options. Hooks reference scripts via `${CLAUDE_PLUGIN_ROOT}/scripts/`.

**Formatter hooks** (PostToolUse) degrade gracefully — exit 0 if the formatter is not installed. **Quality gate scripts** (lint, type check, test, security scan) fail closed — if a language is detected but no tool is available, they exit non-zero.

**Hook scripts** (read JSON from stdin via `jq`):
- `format_file.sh` — PostToolUse (Edit/MultiEdit/Write/NotebookEdit), reads `tool_input.file_path`, dispatches to ruff/gofumpt/rustfmt/swift-format. Always exits 0.
- `lint_file.sh` — PostToolUse (Edit/MultiEdit/Write/NotebookEdit), same input. Returns findings via `additionalContext` JSON. Never exits 2.
- `post_bash_format.sh` — PostToolUse (Bash), reads `tool_input.command`, detects file-creation patterns (`>`, `tee`), formats target file. Always exits 0.
- `block_dangerous.sh` — PreToolUse (Bash), reads `tool_input.command`. Exits 2 with `permissionDecision: "deny"` for dangerous patterns.
- `block_sensitive_write.sh` — PreToolUse (Write/Edit/MultiEdit/NotebookEdit), reads `tool_input.file_path`. Exits 2 for writes to `.env`/credentials/secrets/keys.

**Standalone scripts** (take project directory as `$1`, default `.`):
- `detect_languages.sh`, `lint_project.sh`, `type_check.sh`, `security_scan.sh`, `check_secrets.sh`, `run_tests.sh`, `check_coverage.sh`, `setup_project.sh`, `generate_ci.sh`, `quality_gate.sh`

**Standalone utility scripts** (not invoked by hooks):
- `validate_commit_msg.sh` — validates conventional commit format; invoke manually or from a git hook. Disable with `SNYDER_CONVENTIONAL_COMMITS=false`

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
| `SNYDER_QUALITY_GATE` | `true` | `false` disables the Stop hook quality gate |

## The Persona

Snyder is a character. Short, wiry, bald, dryly sarcastic. All script output and skill interactions should use his voice — dry, clipped, faintly amused, never encouraging without immediately undercutting it. See [references/persona.md](references/persona.md) for the full backstory. No exclamation marks. Ever.

## Extending

**Adding a new language:** Create `references/<language>.md` following the existing pattern (tool config, rationale, CI snippet). Add detection logic to `detect_languages.sh`. Add format/lint/type-check/test dispatching to the respective scripts via case statements on file extension.

**Adding a new hook:** Add an entry to `hooks/hooks.json`. Write or extend a script in `scripts/`. Hook scripts that block must exit 2 and output `permissionDecision: "deny"`.

**Adding a new command:** Create a markdown file in `commands/`. It becomes `/snyder:<filename>`. Use `${CLAUDE_PLUGIN_ROOT}` to reference plugin scripts.

## Testing

### Script tests

```bash
bash tests/run_all.sh
```

410+ tests across 17 test suites covering all core scripts. Tests use fixture directories with temp files; no external tools required (tests skip gracefully when language tools aren't installed).

### Plugin integration

```bash
claude --plugin-dir /path/to/snyder
```

Then try `/snyder:setup`, `/snyder:check`, `/snyder:ci`, or `/snyder:harden`.

## Evals

`evals/evals.json` contains 60 eval test cases across 5 categories: trigger precision (does the skill activate correctly), output quality (does it produce correct configs), persona consistency (does Snyder's voice come through), configuration knobs (do env vars work), and script robustness (graceful degradation).
