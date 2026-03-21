# GitHub Actions CI Reference

Read this before generating any workflow file. Every principle here was learned the hard way -- by someone else, ideally.

---

## Core Principles

Five rules. Non-negotiable.

1. **Parallel jobs, not monoliths.** One job per concern: `format-check`, `lint`, `type-check`, `test`, `security-scan`, `coverage`. Each runs independently, fails independently, shows a clear status in the PR checks list.

2. **SHA-pinned actions.** Every `uses:` line references a full 40-character commit SHA, with the tag in a trailing comment for humans. Not a tag. Not a branch. Not `@v4`. A SHA.

3. **Minimal permissions.** The workflow-level default is `contents: read`. Period. Any job that needs more declares it explicitly, per-job, with a comment explaining why.

4. **Concurrency control.** Every PR workflow uses a concurrency group that cancels in-progress runs when new commits are pushed.

5. **Caching.** Every language has a caching strategy. Use it.

---

## The tj-actions Supply Chain Attack (March 2025)

On March 15, 2025, the `tj-actions/changed-files` action -- used by over 23,000 repositories -- was compromised. An attacker modified the action's code to dump CI secrets into workflow logs, then force-pushed the malicious code to all existing version tags.

Every repository that referenced `tj-actions/changed-files@v44` (or any other mutable tag) was silently running attacker-controlled code.

```yaml
# DANGEROUS -- tag is a mutable pointer
- uses: some-org/some-action@v4

# SAFE -- SHA is immutable
- uses: some-org/some-action@abc123def456789012345678901234567890abcd # v4.2.1
```

Pin every action. Pin `actions/checkout`. Pin `actions/setup-python`. If it appears after `uses:`, it gets a SHA. No exceptions.

---

## Permission Model

```yaml
# Workflow-level -- applies to all jobs unless overridden
permissions:
  contents: read
```

Per-job escalation with comments:

```yaml
jobs:
  deploy:
    permissions:
      contents: read
      deployments: write      # needs to create deployment status
      id-token: write         # needs OIDC token for cloud auth
```

### The `pull_request_target` Trap

Never use `pull_request_target` with a checkout of PR code. This trigger runs with the permissions of the base branch. If you then check out the PR's code and run it, you've given an untrusted fork's code full write access to your repository.

---

## Caching Strategies

### Python

```yaml
- uses: actions/cache@5a3ec84eff668545956fd18022155c47e93e2684 # v4.2.3
  with:
    path: |
      ~/.cache/pip
      ~/.cache/ruff
    key: python-${{ runner.os }}-${{ hashFiles('**/pyproject.toml', '**/requirements*.txt') }}
```

### Go

```yaml
- uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
  with:
    go-version-file: go.mod
    cache: true  # Built-in caching
```

### Rust

```yaml
- uses: Swatinem/rust-cache@9d47c6ad4b02e050fd481d890b2ea34778fd09d6 # v2.7.8
```

Do not try to roll your own Rust caching with `actions/cache`. `rust-cache` handles incremental compilation edge cases you won't think of.

### Swift

```yaml
- uses: actions/cache@5a3ec84eff668545956fd18022155c47e93e2684 # v4.2.3
  with:
    path: |
      .build
      ~/Library/Caches/org.swift.swiftpm
    key: swift-${{ runner.os }}-${{ hashFiles('Package.resolved') }}
```

---

## Concurrency Groups

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}
```

The conditional `cancel-in-progress` ensures main branch pushes always complete (for history), while PR pushes cancel stale runs.

---

## Free Tier Awareness

### Public Repositories

All runners (Linux, macOS, Windows) are free with unlimited minutes.

### Private Repositories

| Runner | Multiplier |
|--------|------------|
| Linux | 1x |
| macOS | **10x** |
| Windows | 2x |

A 10-minute Swift build on macOS eats 100 minutes from your quota. Default to `ubuntu-latest` for everything. Use `macos-latest` only for Swift/Xcode builds.

---

## Matrix Strategies

Use matrix builds for multi-version library testing or cross-platform applications. Skip them for internal apps with a single deployment target.

```yaml
strategy:
  matrix:
    python-version: ["3.10", "3.11", "3.12", "3.13"]
  fail-fast: false  # Show all failures, not just the first
```

Set `fail-fast: false`. The default cancels all matrix jobs when one fails, meaning you only see the first failure per CI run.

---

## Reusable Workflows

When 3+ repos share the same CI pattern, extract a reusable workflow:

```yaml
# In consuming repo:
jobs:
  ci:
    uses: your-org/ci-workflows/.github/workflows/python-ci.yml@<full-sha>
    with:
      python-version: "3.12"
      coverage-threshold: 85
```

Yes, you SHA-pin the reusable workflow reference too.

---

## Status Checks and Branch Protection

Job names in the workflow file become status check names. Choose them deliberately:

```yaml
jobs:
  format-check:
    name: format      # This is what appears in the checks list
  lint:
    name: lint
  type-check:
    name: typecheck
  test:
    name: test
  security:
    name: security
```

Every job that can fail must be a required check. If it's not required, developers will merge when it's red.

---

## Example Workflow: Python

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}

jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: "3.12"
      - run: pip install ruff
      - run: ruff format --check .

  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: "3.12"
      - run: pip install ruff
      - run: ruff check .

  typecheck:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: "3.12"
      - run: pip install mypy
      - run: pip install -e ".[dev]" 2>/dev/null || pip install -r requirements.txt 2>/dev/null || true
      - run: mypy --strict .

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: "3.12"
      - run: pip install -e ".[test]" 2>/dev/null || pip install -r requirements.txt 2>/dev/null || true
      - run: pip install pytest pytest-cov
      - run: pytest --cov --cov-fail-under=80

  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
        with:
          python-version: "3.12"
      - run: pip install ruff pip-audit
      - run: ruff check --select S .
      - run: pip-audit
```

---

## Example Workflow: Go

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}

jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
        with:
          go-version-file: go.mod
      - run: |
          go install mvdan.cc/gofumpt@latest
          test -z "$(gofumpt -l .)"

  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
        with:
          go-version-file: go.mod
      - uses: golangci/golangci-lint-action@4afd733a84b1f43292c63897423277bb7f4313a9 # v6.5.0

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
        with:
          go-version-file: go.mod
          cache: true
      - run: go test -race -cover ./...

  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
        with:
          go-version-file: go.mod
      - run: go install golang.org/x/vuln/cmd/govulncheck@latest
      - run: govulncheck ./...
```

---

## Example Workflow: Rust

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}

env:
  RUSTFLAGS: "-D warnings"
  CARGO_TERM_COLOR: always

jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: dtolnay/rust-toolchain@b3b07ba8b418998c39fb20f53e8b695cdcc97272 # stable
        with:
          components: rustfmt
      - run: cargo fmt --check

  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: dtolnay/rust-toolchain@b3b07ba8b418998c39fb20f53e8b695cdcc97272 # stable
        with:
          components: clippy
      - uses: Swatinem/rust-cache@9d47c6ad4b02e050fd481d890b2ea34778fd09d6 # v2.7.8
      - run: cargo clippy --all-targets --all-features -- -D warnings

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: dtolnay/rust-toolchain@b3b07ba8b418998c39fb20f53e8b695cdcc97272 # stable
      - uses: Swatinem/rust-cache@9d47c6ad4b02e050fd481d890b2ea34778fd09d6 # v2.7.8
      - run: cargo test --all-features

  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - run: cargo install cargo-deny --locked
      - run: cargo deny check
```

---

## Example Workflow: Swift

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}

jobs:
  lint:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - run: brew install swiftlint
      - run: swiftlint lint --strict

  test:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - uses: actions/cache@5a3ec84eff668545956fd18022155c47e93e2684 # v4.2.3
        with:
          path: |
            .build
            ~/Library/Caches/org.swift.swiftpm
          key: swift-${{ runner.os }}-${{ hashFiles('Package.resolved') }}
      - run: swift build -Xswiftc -warnings-as-errors -Xswiftc -strict-concurrency=complete
      - run: swift test --parallel --enable-code-coverage -Xswiftc -warnings-as-errors
```

---

## Quick Reference: SHA Pins for Common Actions

These SHAs will go stale. Verify them before using.

```yaml
- uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
- uses: actions/setup-python@a26af69be951a213d495a4c3e4e4022e16d87065 # v5.6.0
- uses: actions/setup-go@d35c59abb061a4a6fb18e82ac0862c26744d6ab5 # v5.5.0
- uses: actions/cache@5a3ec84eff668545956fd18022155c47e93e2684 # v4.2.3
- uses: dtolnay/rust-toolchain@b3b07ba8b418998c39fb20f53e8b695cdcc97272 # stable
- uses: Swatinem/rust-cache@9d47c6ad4b02e050fd481d890b2ea34778fd09d6 # v2.7.8
- uses: golangci/golangci-lint-action@4afd733a84b1f43292c63897423277bb7f4313a9 # v6.5.0
```

Actions get updated. SHAs don't. That's the whole point.
