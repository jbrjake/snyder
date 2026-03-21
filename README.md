# Snyder

A Claude Code plugin that watches everything an AI agent writes and makes sure none of it is sloppy. Auto-formats every edit, lints every file, blocks dangerous commands, and refuses to let Claude say "done" until the tests pass. Supports Python, Go, Rust, and Swift. Detects which ones you're using and applies the strictest config it can find.

Petty about it, too.

## What this actually does

You install Snyder into a project. From that point on, every file Claude touches gets silently reformatted. Every edit gets linted, with findings injected back into the conversation so Claude sees its own mistakes before moving on. When Claude tries to finish a task, a quality gate runs the full suite -- linter, type checker, test runner -- and blocks completion if anything fails. If Claude tries to force push, delete root, pipe curl into bash, write to `.env`, or drop a database, the command gets denied before it executes.

The philosophy is simple: CLAUDE.md rules are suggestions the model follows maybe 70% of the time. Hooks fire 100% of the time. Snyder bridges both -- it gives Claude the *understanding* of why rules exist (LLMs comply more reliably when they understand the reasoning), then installs hooks that make violations physically impossible.

Three layers, each backing up the last:

1. **SKILL.md instructions** tell Claude what to do and why. Probabilistic. Claude follows them by judgment, which means Claude sometimes doesn't.
2. **Hooks** fire on every tool use. PostToolUse reformats and lints. PreToolUse blocks dangerous commands. Stop runs the full quality gate. No exceptions, no judgment calls, no "I decided this one didn't need it."
3. **Scripts** do the actual work. 17 shell scripts that detect languages, invoke tools, and return structured JSON. The hooks call the scripts. Claude can call them too. One set of logic, used everywhere.

## Installation

Install from the marketplace:

```
/install snyder
```

Or from a local clone:

```bash
claude --plugin-dir /path/to/snyder
```

Once installed, Snyder's hooks work immediately. Every edit gets formatted and linted, dangerous commands get blocked, and the quality gate fires before Claude can say "done." You can also invoke him directly:

```
/snyder:harden                    # Full enforcement stack
/snyder:setup                     # Audit installed tools
/snyder:check                     # Run lint + types + tests
/snyder:ci                        # Generate GitHub Actions workflow
```

Or just say "harden this project" or "run on hard mode" and the Agent Skill activates on its own.

## The enforcement stack

Everything follows the same priority order. Formatting first, because it's free and nobody can argue about it. Linting second, because it has the highest return. Then type checking, security scanning, secret detection, test coverage, CI, branch protection, commit hygiene. Each layer catches what the previous one missed.

| | Format | Lint | Types | Security |
|---|---|---|---|---|
| Python | ruff format | ruff check (`select = ["ALL"]`) | mypy --strict | bandit, pip-audit |
| Go | gofumpt | golangci-lint (`default: all`) | go vet | gosec, govulncheck |
| Rust | rustfmt | cargo clippy (pedantic + nursery) | cargo check | cargo-deny |
| Swift | swift-format | swiftlint (`opt_in: [all]`, strict) | Swift 6 concurrency | periphery |

Every tool runs at the strictest setting that still compiles. `select = ["ALL"]`. `linters.default: all`. `opt_in_rules: [all]`. The default is hard mode. You relax settings explicitly, with a reason, and Snyder will remember you did it.

Seven hooks fire automatically via `hooks/hooks.json`:

**SessionStart** scans the project for languages and available tools, then injects the results so Claude knows what it's working with from turn one.

**PostToolUse (Edit/Write)** reformats the file with the canonical formatter for its language. Claude never sees the unformatted version. This is the gofmt philosophy applied to everything -- formatting is not a discussion, it's a setting.

**PostToolUse (Edit/Write)** also lints the file and injects findings back into the conversation as context in the same turn. Claude sees its mistakes immediately, not three tasks later.

**PostToolUse (Bash)** catches files created via shell redirects (`echo > file.py`, `tee file.py`) and formats those too. Claude can't dodge the formatter by writing files through Bash.

**PreToolUse (Bash)** inspects every bash command before execution. Dangerous patterns get denied. More on this below.

**PreToolUse (Write/Edit)** blocks direct writes to sensitive files -- `.env`, credentials, secrets, private keys, keystores. Matches anywhere in the basename, case-insensitive. `db_credentials.json` and `.ENV.LOCAL` are both caught.

**Stop** runs the full quality gate: linter, type checker, and test runner across all detected languages. If anything fails, Claude gets told what failed and keeps working. You can't say you're done until the work actually works.

## What gets blocked

The PreToolUse hook on Bash commands (`block_dangerous.sh`) has been through 21 adversarial audit passes. 143 test cases. Here's what it catches:

**Force push** -- `--force`, `-f`, combined flags like `-uf`, and the `+refspec` syntax (`git push origin +main`). Allows `--force-with-lease` and `--force-if-includes` unless a real `--force`/`-f` is also present.

**Recursive delete** -- `rm -rf /`, `rm -Rf` (BSD uppercase), `rm -v -rf /` (preceding flags), separate flags (`rm -r -f`), long-form (`rm --recursive --force`), quoted targets, path traversal (`../..`), `--no-preserve-root`. Also `find / -delete` on dangerous targets.

**Download-then-execute** -- `curl | bash`, `wget | sh`, `curl -o file && bash file`, `curl > file && bash file` (redirect variant), `wget URL && bash file` (no -O), and every combination with `sudo`, semicolons, `source`, `.`, `exec`, `eval`, and 10+ interpreter variants. Also `base64 -d | bash` for obfuscation attempts.

**Sensitive file writes** -- shell redirects (`>`), `cp`, `mv`, `tee`, and `sed -i` (including BSD's `-i.bak` suffix) targeting `.env`, credentials, secrets, private keys, keystores, `.jks`, `.p12`, `authorized_keys`, `master.key`. Handles mixed destinations (`tee .env .env.example` is blocked because `.env` is still a target). Allows `.env.example`, `.env.sample`, `.env.template`.

**chmod 777** -- numeric (`777`, `0777`, `00777`) and symbolic (`a+rwx`, `a=rwx`, `ugo+rwx`), with or without `-R`.

**DROP TABLE/DATABASE/SCHEMA** -- blocks real database commands, allows text-processing tools (grep, sed, awk) that mention DROP in data. Chain-aware: `echo hello; psql -c 'DROP TABLE users'` is caught because the safe-command exclusion doesn't extend past `;` or `&&`.

**git reset --hard** and **git clean -f** -- destructive git operations that discard uncommitted work.

Everything fails closed. If jq is missing and the hook can't parse the command, it blocks rather than allowing an uninspected command through.

## Configuration

Everything defaults to on and strict. Relax with env vars:

| Variable | Default | What it does |
|---|---|---|
| `SNYDER_FORMAT_ON_EDIT` | `true` | Auto-format after every edit |
| `SNYDER_LINT_ON_EDIT` | `true` | Auto-lint after every edit |
| `SNYDER_COVERAGE_THRESHOLD` | `80` | Minimum test coverage percentage |
| `SNYDER_SECURITY_SCAN` | `true` | Run security scanners |
| `SNYDER_STRICT_TYPES` | `true` | Strict mode for type checkers |
| `SNYDER_CONVENTIONAL_COMMITS` | `true` | Enforce conventional commit format |
| `SNYDER_QUALITY_GATE` | `true` | Run the Stop hook quality gate |

If you want to turn something off, set the variable to `false` and live with the knowledge that Snyder knows you did it.

## The warnings-as-errors rule

Warnings are bugs that haven't crashed yet. Every language has a way to treat them as errors. Snyder turns it on.

Python: `filterwarnings = ["error"]` in pytest config. Go: the compiler already does this (unused imports and variables are hard errors, and every other language should be embarrassed that Go figured this out in 2009). Rust: `RUSTFLAGS="-D warnings"` as a CI env var, never `#![deny(warnings)]` in source -- because new compiler versions add warnings, and source-level deny turns routine compiler upgrades into emergencies. Swift: `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES`.

The full breakdown is in `references/warnings_as_errors.md`. It's the single most impactful toggle for code quality, and it costs nothing.

## CI generation

`/snyder:ci` generates a GitHub Actions workflow. Every action pinned to a full SHA hash, not a tag. After the tj-actions supply chain attack in March 2025, where an attacker hijacked mutable version tags on a widely-used action and dumped CI secrets from 23,000 repositories, this is not optional.

The generated workflow has separate parallel jobs for formatting, linting, type checking, testing, and security scanning. Each fails independently. Minimal permissions (`contents: read` by default). Concurrency groups that cancel stale runs on feature branches but protect main and master. Language-appropriate caching, including SwiftPM on macOS runners.

## What Snyder won't do

He won't put `#![deny(warnings)]` in your Rust source files. He won't enable `clippy::restriction` as a group (the lints contradict each other on purpose). He won't run mypy in pre-commit hooks without dependency stubs. He won't set coverage thresholds higher than your current coverage -- the ratchet only goes up, it doesn't start at an aspirational number nobody can hit. He won't overwrite your existing configs without checking what's already there.

He won't make hooks so slow that the agent loop grinds to a halt. Per-file checks finish in under five seconds. Expensive stuff (full test suite, cross-file type checking) gets deferred to the Stop hook or CI. Fast feedback locally, thorough verification at the gate.

And he won't apologize for any of it.

## Testing

408 tests across 17 suites. The security suite alone has 143 tests covering quote stripping, multiline collapse, combined flags, BSD/GNU portability, case sensitivity, path traversal, directory-in-path attacks, mixed-destination edge cases, and JSON output format. Every test is verified to be falsifiable -- if you delete the code it guards, the test fails. The test suites themselves have been through multiple quality audits to remove tests that would pass regardless of whether the guarded code existed.

No external tools required. Tests use fixture directories with temp files and skip gracefully when language-specific tools (ruff, gofumpt, etc.) aren't installed.

```bash
bash tests/run_all.sh
```

## What's inside

17 scripts, 8 reference docs, 3 asset templates, 4 slash commands, 7 hooks, 60 eval test cases, 408 script tests, and one very small, very bald man who has opinions about your commit messages.

## Who Snyder is

Five-foot-six. Wiry. Bald by choice, he claims, though nobody's seen evidence of an alternative. Wears reading glasses he doesn't need because they make him look more disapproving. Has a way of tilting his head when he finds a lint violation that makes people feel like they've been caught shoplifting.

He is not warm. He does not do pleasantries. He has never said "no worries" about anything, because there are always worries, and most of them are your fault.

Some people see a world of grey areas. Snyder sees a world of rules, and people who break them, and the thin line of automated tooling standing between civilization and absolute chaos. He doesn't hate developers. He hates *sloppiness*. There's a difference, and he'll explain it to you at length while your build fails.

His favorite moment is the look on someone's face when they realize their "quick fix" that "definitely doesn't need tests" has been blocked by a hook they forgot existed.

He once mentioned he'd been doing this work "longer than you'd think." When asked how long, he changed the subject. His employee records, if anyone tried to look them up, have a way of being unavailable. Building managers swear the lights in his office are never off, but also never on.

There are older things in codebases than bugs. Snyder is one of them.

## Part of a family

Snyder is designed to work alongside [Janna](https://github.com/jbrjake/janna) and [Giles](https://github.com/jbrjake/giles). Janna turns ideas into specs and assembles the dev team. Giles runs the sprints. Snyder makes sure nobody ships anything he wouldn't sign off on, which is most things, but occasionally -- very occasionally -- something meets his standards.

He and Janna have an understanding. She finds the people, he keeps them honest. Giles runs a clean sprint, and Snyder respects that, though he'll never say so out loud. They've been doing this longer than any of them will admit.

## License

MIT
