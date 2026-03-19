> **Note:** This is the original design document written before implementation. The project name changed from `code-guardian` to `snyder`, and environment variable prefixes changed from `GUARDIAN_*` to `SNYDER_*`. The design principles and architecture described here remain accurate.

# Blueprint: `code-guardian` — Automated Code Quality Enforcement Skill for Claude Code Agents

## Purpose

This document is a design guide for building a Claude Code skill (via `skill-creator`) that enforces code quality best practices deterministically across any code project where the skill is installed. The skill should work for Python, Go, Rust, and Swift projects, auto-detecting the language(s) in use and applying the appropriate tooling.

The core philosophy: **never rely on Claude's probabilistic compliance when deterministic enforcement is possible.** CLAUDE.md rules are suggestions the model follows ~70% of the time. Hooks are enforced 100% of the time. This skill bridges both worlds — it provides Claude with knowledge of *what* to enforce and *why*, while also installing hooks that make violations physically impossible to merge or commit.

---

## Architecture Overview

The skill has three layers that mirror the defense-in-depth model from traditional CI/CD:

```
┌─────────────────────────────────────────────────┐
│  Layer 1: SKILL.md Instructions (Probabilistic) │
│  Claude reads these and follows them by judgment │
│  - coding standards, rationale, tool configs     │
│  - "why" behind each rule                        │
└─────────────┬───────────────────────────────────┘
              │ reinforced by
┌─────────────▼───────────────────────────────────┐
│  Layer 2: Hooks (Deterministic)                  │
│  Fire on every tool use, no exceptions           │
│  - PostToolUse: auto-format, auto-lint on edit   │
│  - PreToolUse: block writes that fail checks     │
│  - Stop: run full suite before task completion    │
└─────────────┬───────────────────────────────────┘
              │ backed by
┌─────────────▼───────────────────────────────────┐
│  Layer 3: Scripts (Executable Enforcement)        │
│  Bundled shell/python scripts the hooks invoke   │
│  - language detection, tool invocation            │
│  - exit code 2 = hard block                      │
│  - JSON output for hook communication             │
└─────────────────────────────────────────────────┘
```

### Why three layers?

The SKILL.md body gives Claude the *understanding* of why rules exist — this matters bc LLMs follow rules more reliably when they understand the reasoning. The hooks provide *deterministic enforcement* that can't be bypassed by the model deciding it knows better. The scripts provide *reusable logic* that both hooks and Claude can invoke, avoiding the anti-pattern where every subagent independently reinvents the same helper.

---

## Skill Directory Structure

```
code-guardian/
├── SKILL.md                          # Core skill instructions + frontmatter
├── scripts/
│   ├── detect_languages.sh           # Scan project for language indicators
│   ├── format_file.sh                # Auto-format a single file by extension
│   ├── lint_file.sh                  # Lint a single file by extension
│   ├── lint_project.sh               # Full project lint (all languages)
│   ├── type_check.sh                 # Run type checker(s) for detected languages
│   ├── security_scan.sh              # Run security scanners for detected languages
│   ├── check_secrets.sh              # Run secret detection (gitleaks/detect-secrets)
│   ├── run_tests.sh                  # Run test suite with coverage
│   ├── check_coverage.sh             # Verify coverage meets threshold
│   ├── validate_commit_msg.sh        # Conventional commit format check
│   ├── setup_project.sh              # Install/verify required tools exist
│   └── generate_ci.sh                # Generate GitHub Actions workflow
├── references/
│   ├── python.md                     # Python-specific config: ruff, mypy, pyright, pytest
│   ├── golang.md                     # Go-specific config: golangci-lint, gofumpt, govulncheck
│   ├── rust.md                       # Rust-specific config: clippy, rustfmt, cargo-deny, miri
│   ├── swift.md                      # Swift-specific config: SwiftLint, swift-format, periphery
│   ├── github_actions.md             # CI workflow templates per language
│   ├── branch_protection.md          # GitHub branch protection / ruleset setup guide
│   └── warnings_as_errors.md         # Per-language flags for promoting warnings to errors
├── assets/
│   ├── pre-commit-config.yaml        # Template .pre-commit-config.yaml
│   ├── codecov.yml                   # Template Codecov configuration
│   └── dependabot.yml                # Template .github/dependabot.yml
└── evals/
    └── evals.json                    # Test cases for skill-creator eval loop
```

---

## SKILL.md Design

### Frontmatter

```yaml
---
name: code-guardian
description: >
  Enforce code quality best practices across Python, Go, Rust, and Swift projects
  through automated tooling, hooks, and CI configuration. Use this skill whenever
  the user mentions code quality, linting, formatting, type checking, CI setup,
  pre-commit hooks, GitHub Actions workflows, branch protection, security scanning,
  test coverage, warnings-as-errors, or asks to set up a new project with best
  practices. Also use when the user asks to "harden" a project, run on "hard mode",
  enforce standards, or make a codebase stricter. Use even if the user just says
  something like "set up linting" or "add CI" — this skill covers the full stack.
---
```

The description is deliberately "pushy" per skill-creator guidance — Claude undertriggers skills by default, so the description should enumerate many concrete trigger phrases. The eval loop (step 2 in skill-creator) should test both obvious triggers ("set up ruff for my python project") and subtle ones ("i want to make sure nobody can merge bad code").

### Body Structure

The SKILL.md body should follow this outline. Target <400 lines, with detailed per-language configs in `references/*.md` files.

```
# Code Guardian

## Philosophy (brief — 5-10 lines)
- Fail closed, not open
- Automate everything, trust nothing
- Strictest config as default, carve exceptions explicitly
- Shift left but verify right
- Fast feedback loops

## How This Skill Works
- On first invocation: detect project language(s), assess current state
- Recommend and apply tooling in priority order (formatting → linting → type checking → security → tests → CI)
- Install hooks that enforce rules deterministically
- Generate GitHub Actions CI config
- Generate branch protection instructions

## Language Detection
- Run `scripts/detect_languages.sh` to identify project languages
- Read the appropriate `references/<language>.md` for detailed config
- For multi-language projects, apply all relevant configs

## Priority Order of Enforcement
1. Formatting (zero-config, zero-controversy, immediate value)
2. Linting with warnings-as-errors (highest bang-for-buck)
3. Type checking in strict mode (catches logic errors)
4. Security scanning (table stakes, near-zero cost)
5. Secret detection (catastrophic downside if skipped)
6. Test coverage thresholds (prevents silent regression)
7. CI pipeline (the authoritative gate)
8. Branch protection (the policy layer)
9. Commit hygiene (nice-to-have, lower priority)

## Hook Installation
[Instructions for installing hooks — see Hook Design section below]

## CI Generation
[Instructions for generating GitHub Actions — see CI Design section below]

## What NOT To Do
- Don't put #![deny(warnings)] in Rust source code — use RUSTFLAGS env var in CI only
- Don't enable clippy::restriction as a group — cherry-pick individual lints
- Don't run mypy in pre-commit without dependency stubs — run in CI instead
- Don't set coverage thresholds higher than current coverage — ratchet up gradually
- Don't use mutable tag references for GitHub Actions — pin to full SHAs
```

---

## Hook Design

This is the most critical section. Hooks are the mechanism that converts probabilistic compliance into deterministic enforcement. The skill should install these hooks into `.claude/settings.json` at the project level.

### PostToolUse → Auto-Format on Every Edit

**Event:** `PostToolUse`
**Matcher:** `Edit|MultiEdit|Write`
**Type:** `command`
**Script:** `scripts/format_file.sh`

**What it does:** After every file write/edit by Claude, immediately run the canonical formatter for that file's language. This is invisible to Claude — the file is silently reformatted after every touch.

**Why:** Eliminates formatting drift entirely. Claude never needs to "remember" to format — it happens automatically. This is the Go community's `gofmt` philosophy applied universally.

**Implementation notes:**
- The script reads `tool_input.file_path` from stdin JSON via `jq`
- Dispatches to the right formatter based on file extension:
  - `.py` → `ruff format`
  - `.go` → `gofumpt -w` (strictly superior to gofmt — adds extra rules)
  - `.rs` → `rustfmt`
  - `.swift` → `swift-format format -i` or `swiftformat`
- Exit code 0 always (formatting should never block, just fix)
- Falls through silently if formatter isn't installed or file type is unknown

### PostToolUse → Auto-Lint on Every Edit

**Event:** `PostToolUse`
**Matcher:** `Edit|MultiEdit|Write`
**Type:** `command`
**Script:** `scripts/lint_file.sh`

**What it does:** After every file write/edit, run the linter on just that file and inject any findings as `additionalContext` back to Claude so it can self-correct.

**Why:** Immediate feedback loop. Claude sees lint errors in the same turn it made them, before moving on to the next task. This is "shift left" taken to the extreme — the check runs *during* the agent loop, not after.

**Implementation notes:**
- `.py` → `ruff check --output-format=text`
- `.go` → `golangci-lint run --fast` (single file mode)
- `.rs` → `cargo clippy -- -D warnings` (project-wide, but fast with incremental compilation)
- `.swift` → `swiftlint lint --path`
- Return findings via `additionalContext` field in hook output JSON so Claude sees them
- Do NOT use exit code 2 here — lint findings should inform Claude, not block it mid-task

### Stop → Full Quality Gate Before Task Completion

**Event:** `Stop`
**Type:** `agent` (not command — this needs tool access to inspect the codebase)
**Timeout:** 120 seconds

**What it does:** When Claude tries to finish a task, spawn a subagent that:
1. Runs the full linter suite with warnings-as-errors
2. Runs the type checker in strict mode
3. Runs the test suite
4. Checks that all tests pass
5. Returns `{"decision": "block", "reason": "..."}` if anything fails

**Why:** This is the "you can't say you're done until the work actually works" pattern. It's the single most impactful hook for code quality bc it catches everything the per-file hooks might miss (cross-file type errors, broken tests, import issues).

**Implementation notes:**
- Use `type: "agent"` with a prompt like: "Run the project's full quality checks. Execute `scripts/lint_project.sh`, `scripts/type_check.sh`, and `scripts/run_tests.sh` in sequence. If any fail, report exactly what failed. Only approve stopping if all checks pass."
- The agent hook has access to Read, Bash, Grep — it can inspect failures and give Claude actionable feedback
- Consider adding `scripts/check_secrets.sh` to the gate for security-sensitive projects

### PreToolUse → Block Dangerous Patterns

**Event:** `PreToolUse`
**Matcher:** `Bash`
**Type:** `command`

**What it does:** Inspect every bash command before execution and deny dangerous patterns:
- `git push --force` (protects production branches)
- `rm -rf /` or broad recursive deletes
- `curl | bash` (untrusted code execution)
- Writes to protected paths (`.env`, secrets, migration files)
- `chmod -R 777`

**Why:** Safety net. Claude occasionally does destructive things when working autonomously. This hook makes destructive commands physically impossible.

**Implementation notes:**
- Use `hookSpecificOutput.permissionDecision: "deny"` with a clear reason
- Keep the pattern list in a config file so users can customize
- Don't over-block — if Claude can't do its job, the hook is worse than useless

### SessionStart → Context Injection

**Event:** `SessionStart`
**Type:** `command`

**What it does:** At session start, run `scripts/detect_languages.sh` and inject the results as context so Claude knows what languages and tools are available in this project from the very first turn.

**Why:** Without this, Claude might waste turns discovering the project structure. With it, Claude starts every session knowing "this is a Python+Rust project with ruff, mypy, and clippy available."

---

## Reference File Design

Each `references/<language>.md` file should contain:

### 1. Tool Configuration (the "what")

Concrete config file contents that the skill should generate or verify. For example:

**`references/python.md`** should include:
- `pyproject.toml` sections for ruff (select = ["ALL"] with specific ignores), mypy (strict = true + extra flags), pytest (filterwarnings = ["error"], coverage config)
- Pre-commit hook config entries
- The ruff rules that conflict and must be ignored (D203 vs D211, COM812 vs ISC001)
- Pyright strict mode config as an alternative/complement to mypy
- bandit/pip-audit integration

**`references/golang.md`** should include:
- `.golangci.yml` with the "golden config" approach (start with `linters.default: all`, disable specific false-positive-heavy linters)
- gofumpt config (strictly superior to gofmt)
- gosec config with `audit: true`
- govulncheck integration
- The `go vet` shadow analyzer flag

**`references/rust.md`** should include:
- `Cargo.toml` `[lints.clippy]` section with all=deny, pedantic=warn, nursery=warn
- Why NOT to enable `clippy::restriction` as a group (lints deliberately contradict each other)
- Cherry-picked restriction lints worth enabling: `unwrap_used`, `expect_used`, `print_stdout`, `dbg_macro`
- `rustfmt.toml` for stable options (and note about nightly-only options)
- `cargo-deny` `deny.toml` template (advisories, licenses, bans, sources)
- `cargo-audit` vs `cargo-deny` comparison (deny is superset)
- Miri setup for unsafe code detection
- `RUSTFLAGS="-D warnings"` as env var, NOT `#![deny(warnings)]` in source
- `cargo-mutants` for mutation testing with `--in-diff` for PR feedback

**`references/swift.md`** should include:
- `.swiftlint.yml` with `opt_in_rules: [all]` and `strict: true`
- `swift-format` vs `SwiftFormat` (Nick Lockwood) comparison and when to use which
- Swift 6 language mode for strict concurrency (`-strict-concurrency=complete`)
- `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` build setting
- Periphery for dead code detection
- Note about Swift 6.2's "approachable concurrency" reducing false positives

### 2. Warnings-as-Errors Flags (the "hard mode toggle")

**`references/warnings_as_errors.md`** should be a cross-cutting reference:

| Language | Flag / Config | Where to Set | Gotchas |
|----------|--------------|--------------|---------|
| Python | `filterwarnings = ["error"]` in pyproject.toml | pytest config | Add ignore entries for third-party warnings you can't fix |
| Python | `python -W error` | CLI invocation for non-test code | |
| Go | N/A — compiler has no warning level | Built-in | Unused imports/vars are already hard errors |
| Go | `issues-exit-code: 1` (default) | golangci-lint config | |
| Rust | `RUSTFLAGS="-D warnings"` | CI env var | Do NOT put `#![deny(warnings)]` in source — new compiler versions add warnings that break builds |
| Rust | `cargo clippy -- -D warnings` | CI command | |
| Swift | `-warnings-as-errors` | swiftc flag | |
| Swift | `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` | Xcode build settings | |
| Swift | `strict: true` | SwiftLint config | |

### 3. Rationale (the "why")

Each reference file should explain *why* each rule exists — not just what to configure. Per the skill-creator's own guidance: "Try hard to explain the **why** behind everything... Today's LLMs are *smart*." Claude follows rules more reliably when it understands the reasoning.

Example: Don't just say "enable errcheck in golangci-lint." Say: "errcheck catches unchecked errors, which is the #1 most common bug in Go code. Go's error handling pattern means every function that can fail returns an error, but the compiler doesn't force you to check it. errcheck does. Enable `check-type-assertions: true` and `check-blank: true` for maximum coverage — type assertions that panic and errors assigned to `_` are both real bugs hiding in plain sight."

---

## CI Generation Design

The `references/github_actions.md` file should contain workflow templates. Key design principles:

### Parallel Jobs, Not Monoliths

Separate concerns into independent CI jobs: `format-check`, `lint`, `type-check`, `test`, `security-scan`, `coverage`. Each runs in parallel, fails independently, and shows a clear status in the PR checks list.

### Pin Actions to SHA Hashes

After the tj-actions supply chain attack in March 2025, this is non-negotiable. Every action reference should use full SHA, not tags:
```yaml
- uses: actions/checkout@692973e3d937129bcbf40652eb9f2f61becf3332 # v4.1.7
```

### Minimal Permissions

```yaml
permissions:
  contents: read
```
Grant additional permissions per-job only as needed. Never use `pull_request_target` with PR code checkout.

### Concurrency Control

```yaml
concurrency:
  group: "${{ github.workflow }}-${{ github.ref }}"
  cancel-in-progress: true
```
Cancels redundant runs when new commits are pushed.

### Caching

- Rust: `Swatinem/rust-cache@v2`
- Python: `actions/cache` with `~/.cache/pip` and `~/.cache/ruff`
- Go: built-in caching in `actions/setup-go`

### Free Tier Awareness

Public repos get unlimited GitHub Actions minutes on Linux runners. macOS runners carry a 10x multiplier for private repos but are free for public. The skill should note this and default to Linux runners, using macOS only for Swift builds that require Xcode.

---

## Branch Protection / Ruleset Generation

The `references/branch_protection.md` file should contain step-by-step instructions (with screenshots or exact setting names) for configuring:

1. **Required status checks** — each CI job name must be listed
2. **Require branches to be up to date before merging** — prevents merge skew
3. **Do not allow bypassing the above settings** — applies to admins too
4. **Require signed commits** (optional but recommended)
5. **CODEOWNERS file** — auto-assign reviewers per path, protect the CODEOWNERS file itself
6. **Merge queue** (for org-owned repos) — eliminates the TOCTOU race between independent PR CI runs

Note: GitHub Rulesets are the modern replacement for branch protection rules. The skill should explain both and recommend rulesets for new projects, since that's where GitHub is investing.

---

## Eval Design

The skill should ship with evals in `evals/evals.json` covering these categories:

### Trigger Precision Evals (for skill-creator's description optimizer)

Should-trigger queries:
- "set up linting for my python project"
- "i want to make sure nobody can push bad code to main"
- "add CI to this repo, we're using go and rust"
- "how do i treat warnings as errors in rust"
- "can you harden this codebase? we keep getting sloppy PRs"
- "set up pre-commit hooks"
- "add ruff to this project with the strictest possible config"
- "i need branch protection rules that prevent anyone from bypassing CI"

Should-NOT-trigger queries:
- "write a fibonacci function in python"
- "explain how goroutines work"
- "help me debug this segfault in my rust code"
- "what's the difference between struct and class in swift"
- "review this PR for logic errors" (code review, not quality tooling)

### Output Quality Evals

Test cases should cover:
1. **Fresh Python project** — does it generate correct ruff, mypy, pytest configs?
2. **Fresh Rust project** — does it set up clippy with correct deny levels, rustfmt, cargo-deny?
3. **Multi-language project (Python + Go)** — does it handle both correctly?
4. **Existing project with partial setup** — does it detect what's already configured and only add what's missing?
5. **Hook installation** — does it produce valid `.claude/settings.json` hook config?
6. **CI generation** — does it produce a working GitHub Actions workflow with pinned SHAs?

Assertions should be concrete and programmatically verifiable:
- "pyproject.toml contains `select = [\"ALL\"]` under `[tool.ruff.lint]`"
- "`.claude/settings.json` contains a PostToolUse hook matching `Edit|MultiEdit|Write`"
- "GitHub Actions workflow pins all actions to SHA hashes, not tags"
- "Rust CI sets `RUSTFLAGS: \"-D warnings\"` as an environment variable"

---

## Interaction with skill-creator

To build this skill, feed this blueprint to `skill-creator` as follows:

1. **Create mode**: "I want to build a skill called code-guardian. Here is the blueprint: [this document]. Start by writing the SKILL.md and the core scripts."

2. **Eval mode**: After the first draft, create evals covering the trigger precision and output quality cases above. Run them. The skill-creator will spawn subagents to test each case with and without the skill.

3. **Improve mode**: Based on eval results, iterate. Common failure modes to watch for:
   - Skill tries to install tools that aren't available → add `which` checks in scripts
   - Generated configs have syntax errors → add config validation in scripts
   - Hook JSON output format is wrong → test hooks with `echo '{}' | ./script.sh`
   - Skill doesn't trigger for casual phrasing → optimize description with `run_loop.py`

4. **Benchmark mode**: Compare skill-vs-no-skill on the test cases. The skill should show measurable improvement in code quality setup speed and correctness.

5. **Description optimization**: Run `run_loop.py` with the trigger eval set to optimize the frontmatter description for maximum activation accuracy.

---

## Tradeoffs and Configuration Surface

The skill should expose these user-configurable knobs (via CLAUDE.md or env vars):

| Knob | Default | Description |
|------|---------|-------------|
| `GUARDIAN_COVERAGE_THRESHOLD` | 80 | Minimum test coverage % to enforce |
| `GUARDIAN_STOP_HOOK_ENABLED` | true | Whether to run full quality gate on Stop |
| `GUARDIAN_FORMAT_ON_EDIT` | true | Auto-format after every edit |
| `GUARDIAN_LINT_ON_EDIT` | true | Auto-lint after every edit (can be slow for large Rust projects) |
| `GUARDIAN_SECURITY_SCAN` | true | Include security scanning in CI |
| `GUARDIAN_STRICT_TYPES` | true | Use strict mode for type checkers |
| `GUARDIAN_CONVENTIONAL_COMMITS` | false | Enforce conventional commit format |
| `GUARDIAN_SIGNED_COMMITS` | false | Require GPG/SSH signed commits |

The default configuration represents "hard mode" — everything on, strictest settings. Users can relax specific knobs. This follows the principle: **start strict, carve exceptions explicitly.**

---

## Anti-Patterns to Avoid

1. **Don't make hooks too slow.** Per-file formatting and linting must complete in <5 seconds or they'll tank the agent loop. Use `--fast` flags where available. Defer expensive checks (full test suite, mutation testing, fuzz testing) to the Stop hook or CI.

2. **Don't block Claude from doing its job.** PreToolUse deny hooks should be surgical — block genuinely dangerous commands, not anything that looks vaguely risky. Over-blocking makes the agent useless.

3. **Don't duplicate CI logic in hooks.** Hooks are the fast local feedback loop. CI is the authoritative gate. They complement each other; they shouldn't be identical. Hooks catch 80% of issues instantly. CI catches the remaining 20% rigorously.

4. **Don't hardcode tool paths.** Scripts should use `which` / `command -v` to find tools and gracefully degrade if a tool isn't installed. The skill should suggest installing missing tools, not crash.

5. **Don't generate configs that conflict with existing ones.** The skill should check for existing `pyproject.toml`, `Cargo.toml`, `.golangci.yml`, etc. and merge or warn rather than overwrite.

6. **Don't forget the ratchet.** Coverage thresholds should be set to the project's *current* coverage, not an aspirational number. The goal is monotonic improvement — coverage can only go up or stay flat, never silently decrease.

---

## Summary: Mapping General Principles to Skill Components

| Principle | Implementation |
|-----------|---------------|
| Never trust humans when you can trust machines | Hooks enforce rules 100% of the time vs CLAUDE.md's ~70% |
| Defense in depth | SKILL.md instructions → Hooks → CI → Branch protection |
| Fail closed, not open | Stop hook blocks completion until all checks pass |
| Shift left but verify right | PostToolUse hooks = instant feedback; CI = authoritative gate |
| Separate concerns | Independent CI jobs; independent hooks per concern |
| Canonical formatting eliminates arguments | PostToolUse auto-format hook — invisible, automatic, non-negotiable |
| Warnings-as-errors is the hard mode toggle | Per-language flags in `references/warnings_as_errors.md` |
| Pin your dependencies | SHA-pinned GitHub Actions; version-pinned pre-commit hooks |
| Strictest config as default | `select = ["ALL"]`, `linters.default: all`, `opt_in_rules: [all]` |
| Type systems are highest-leverage analysis | mypy strict, errcheck, clippy pedantic, Swift 6 concurrency |
| Security scanning is table stakes | cargo-deny, gosec, bandit/ruff S rules, gitleaks, detect-secrets |
| Coverage thresholds prevent regression | Ratcheting coverage with `--cov-fail-under` / `--fail-under-lines` |
| Merge queue solves concurrency | Branch protection config in `references/branch_protection.md` |
| Invest in fast checks | Per-file hooks use fast single-file mode; expensive checks deferred to Stop/CI |
