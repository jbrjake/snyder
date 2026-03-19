# Rust Configuration Reference

You are reading this because someone has a Rust project and wants it held to a standard. Good. Rust already has opinions. Snyder has more.

Rust's compiler is the strictest mainstream compiler in existence, and people still find ways to write bad code in it. Impressive, really. The tooling below closes the gaps the compiler leaves open -- and there are more of them than the Rust evangelists would like to admit.

---

## Cargo.toml: `[lints]` Section

Since Rust 1.74, lint levels belong in `Cargo.toml`. Not in source files. Not scattered across `#![allow(...)]` attributes like confetti. In the manifest, where they can be audited, diffed, and enforced.

```toml
[lints.rust]
unsafe_code = "forbid"

[lints.clippy]
all = { level = "deny", priority = -1 }
pedantic = { level = "warn", priority = -1 }
nursery = { level = "warn", priority = -1 }

# Overrides for pedantic lints that generate more noise than signal
module_name_repetitions = "allow"
must_use_candidate = "allow"

# Cherry-picked restriction lints (see below for why you cherry-pick these)
unwrap_used = "warn"
expect_used = "warn"
print_stdout = "warn"
print_stderr = "warn"
dbg_macro = "warn"
todo = "warn"
unimplemented = "warn"
wildcard_enum_match_arm = "warn"
string_to_string = "warn"
str_to_string = "warn"
self_named_module_files = "warn"
rest_pat_in_fully_bound_structs = "warn"
redundant_type_annotations = "warn"
```

### Why these levels

**`all = "deny"`** -- The `clippy::all` group is clippy's default set. These are not controversial. They catch real bugs: infinite loops, incorrect comparisons, known API misuse. If your code trips these, the code is wrong. Deny, not warn -- warnings get ignored, and I have the incident reports to prove it.

**`pedantic = "warn"`** -- Pedantic lints catch style issues and subtle correctness problems: missing `#[must_use]` annotations, needless borrows, implicit clones. They are warn, not deny, because some of them are genuinely debatable. You review the warnings. You fix most of them. You `allow` the ones that do not apply -- explicitly, with a comment explaining why. That comment is for me.

**`nursery = "warn"`** -- Nursery lints are "unstable" only in the sense that clippy's team has not committed to their exact behavior. They still catch real problems. Warn level because they may produce false positives across clippy upgrades.

**`unsafe_code = "forbid"`** -- Not deny. Forbid. The difference: `deny` can be overridden with `#[allow(unsafe_code)]` in downstream code. `forbid` cannot. If you need unsafe, you need a separate crate with a safety audit, not a `#[allow]` attribute and a prayer.

---

## Why NOT to Enable `clippy::restriction` as a Group

I will say this once: **do not enable `clippy::restriction` as a group.**

The restriction group is not like `pedantic`. Pedantic lints are merely strict. Restriction lints are *deliberately contradictory*. They are a menu, not a preset. Clippy's own documentation says this. Enabling them all produces a codebase that cannot compile because lint A demands what lint B forbids.

| Lint A | Lint B | The contradiction |
|--------|--------|-------------------|
| `implicit_return` (warn against implicit returns) | `needless_return` (warn against explicit returns) | Every function return violates one of them. |
| `exhaustive_enums` (warn against non-exhaustive enums) | `non_exhaustive_omitted_patterns` expects `#[non_exhaustive]` | You cannot satisfy both. |
| `pattern_type_mismatch` (force explicit dereferencing) | General ergonomics of Rust pattern matching | Makes idiomatic Rust unwritable. |
| `std_instead_of_core` (forbid std) | Most real-world Rust code | Only relevant for `no_std` crates. |
| `missing_docs_in_private_items` | Internal code that changes constantly | Generates stale documentation worse than no documentation. |

The restriction group exists so you can browse it and pick the lints that match your project's specific constraints. The ones worth cherry-picking are listed in the `Cargo.toml` snippet above.

**`unwrap_used` / `expect_used`** -- Every `.unwrap()` is a panic waiting to happen. I have personally watched three production services go down because someone was "sure" that `Option` would never be `None`. Use `?` propagation, pattern matching, or `.unwrap_or_else()` with actual error handling.

**`print_stdout` / `print_stderr`** -- `println!` is not logging. It does not have timestamps, log levels, structured fields, or any of the things you need when something goes wrong at 3am. Use `tracing` or `log`.

**`dbg_macro`** -- `dbg!` is for local debugging sessions. It writes to stderr with file and line numbers. If it ships to production, you have published your source file paths to your users.

**`todo` / `unimplemented`** -- These panic at runtime. They are bookmarks, not implementations. If your CI is green with `todo!()` in the code, your CI is lying to you.

**`wildcard_enum_match_arm`** -- The wildcard `_` arm in a match on your own enum silently swallows new variants. Exhaustive matching exists for a reason.

**`string_to_string` / `str_to_string`** -- Use `.to_owned()` or `.into()` instead. `.to_string()` goes through the `Display` trait, which is a formatting operation, not a type conversion.

---

## `rustfmt.toml`

Formatting is not a discussion. It is a setting. Here is the setting:

```toml
edition = "2021"
```

That is the entire stable `rustfmt.toml` for most projects.

### Stable options you may actually want to set

| Option | Default | Notes |
|--------|---------|-------|
| `edition` | `"2015"` | Set this to match your `Cargo.toml` edition. |
| `max_width` | `100` | Maximum line width. 100 is reasonable. 120 is tolerable. |
| `hard_tabs` | `false` | Spaces. This is not a debate. |
| `tab_spaces` | `4` | Rust convention is 4 spaces. |
| `newline_style` | `"Auto"` | Set to `"Unix"` if your team has Windows developers. |

### Nightly-only options and why you do not use them

Rustfmt has a large set of options gated behind nightly: `imports_granularity`, `group_imports`, `wrap_comments`, `format_code_in_doc_comments`.

Do not depend on nightly-only options:

1. Nightly rustfmt can change formatting between versions. Every file shows a diff.
2. Options can be renamed, removed, or change behavior.
3. It creates a hidden toolchain dependency via `rust-toolchain.toml`.

---

## `cargo-deny`: The Supply Chain Gate

`cargo-deny` checks your dependency tree for security advisories, license violations, duplicate crate versions, and untrusted sources. `cargo-audit` does part of this job. `cargo-deny` is a strict superset. Use `cargo-deny`.

### `deny.toml` template

```toml
[advisories]
vulnerability = "deny"
yanked = "deny"
unmaintained = "warn"
unsound = "warn"
ignore = []

[licenses]
unlicensed = "deny"
allow = [
    "MIT",
    "Apache-2.0",
    "Apache-2.0 WITH LLVM-exception",
    "BSD-2-Clause",
    "BSD-3-Clause",
    "ISC",
    "Unicode-DFS-2016",
    "Unicode-3.0",
    "Zlib",
    "BSL-1.0",
    "0BSD",
    "CC0-1.0",
]
confidence-threshold = 0.8

[bans]
multiple-versions = "warn"
wildcards = "deny"
highlight = "all"

[sources]
unknown-registry = "deny"
unknown-git = "deny"
allow-registry = ["https://github.com/rust-lang/crates.io-index"]
allow-git = []
```

**Advisories** -- You are pulling code written by strangers off the internet and compiling it into your binary. The least you can do is check whether it has known vulnerabilities.

**Licenses** -- License compliance is not a suggestion. The allow-list approach forces a human decision when a new dependency introduces an unvetted license.

**Bans** -- `wildcards = "deny"` prevents `*` version requirements, which are the dependency equivalent of "I do not care what happens."

**Sources** -- `unknown-git = "deny"` ensures all dependencies come from crates.io. Git dependencies bypass checksum verification.

---

## `RUSTFLAGS="-D warnings"` -- The Right Way

Set this in CI. Do not put `#![deny(warnings)]` in your source code.

`#![deny(warnings)]` in source code is a landmine:

1. You write code. It compiles. No warnings.
2. A new `rustc` ships. It adds a new lint. Your code now has a warning.
3. `#![deny(warnings)]` makes that a hard error.
4. Your code no longer compiles. Nothing changed in your code. The compiler changed.
5. Everyone downstream of you is blocked.

The correct approach:

```yaml
env:
  RUSTFLAGS: "-D warnings"
```

This achieves "warnings are errors" scoped to CI. When a new compiler adds a warning, your CI catches it, you fix it on your schedule, and nobody downstream is affected.

---

## Miri: Detecting Undefined Behavior in Unsafe Code

Miri interprets Rust's MIR and detects undefined behavior in unsafe code: out-of-bounds access, use-after-free, invalid uninitialized data, Stacked Borrows violations, data races.

### When to use Miri

If your project contains `unsafe` blocks or calls FFI functions. If you set `unsafe_code = "forbid"` and have no FFI, you do not need Miri.

### Setup

```yaml
miri:
  name: Miri
  runs-on: ubuntu-latest
  steps:
    - uses: actions/checkout@<pinned-sha>
    - uses: dtolnay/rust-toolchain@nightly
      with:
        components: miri
    - name: Run Miri
      run: cargo +nightly miri test
      env:
        MIRIFLAGS: "-Zmiri-strict-provenance -Zmiri-symbolic-alignment-check"
```

### Recommended flags

| Flag | Purpose |
|------|---------|
| `-Zmiri-strict-provenance` | Catches integer-to-pointer casts that are semantically undefined |
| `-Zmiri-symbolic-alignment-check` | Catches alignment violations that work on x86 but crash on ARM |
| `-Zmiri-preemption-rate=0.1` | Randomly preempts threads to surface data races |
| `-Zmiri-leak-check` | Detects memory leaks |

### Limitations

Miri cannot execute FFI calls to non-Rust code. It is slow (10-100x). Run it in a dedicated CI job, not the main pipeline.

---

## `cargo-mutants`: Mutation Testing

Tests that pass are not proof of correctness. Mutation testing answers: if I break the code, do the tests notice?

### PR-scoped run (practical for CI)

```bash
git diff origin/main...HEAD > git.diff
cargo mutants --in-diff git.diff --timeout 60
```

`--in-diff` restricts mutations to lines touched by the PR. Full mutation testing takes hours; this finishes in minutes.

### CI integration

```yaml
mutants:
  name: Mutation Testing
  runs-on: ubuntu-latest
  if: github.event_name == 'pull_request'
  steps:
    - uses: actions/checkout@<pinned-sha>
      with:
        fetch-depth: 0
    - uses: dtolnay/rust-toolchain@stable
    - run: cargo install cargo-mutants
    - run: git diff origin/${{ github.base_ref }}...HEAD > pr.diff
    - run: cargo mutants --in-diff pr.diff --timeout 60
```

Surviving mutants indicate missing test coverage, tests that assert the wrong thing, or dead code.

---

## Summary of Files to Create

| File | Purpose |
|------|---------|
| `Cargo.toml` `[lints]` section | Clippy and compiler lint levels |
| `rustfmt.toml` | Formatting rules (keep it minimal) |
| `deny.toml` | Supply chain security, license compliance |
| `.github/workflows/rust.yml` | CI pipeline with parallel jobs |

Every rule above has a reason. Every reason has a story. Most of those stories end with someone on-call at 2am wishing they had listened. I do not wish. I enforce.
