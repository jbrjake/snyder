# Warnings as Errors: The Hard Mode Toggle

A warning is a bug that hasn't had the decency to crash yet. It is a compiler or linter politely suggesting that something is wrong while letting you proceed anyway, like a building inspector noting structural cracks and then signing off on occupancy. Unacceptable.

Treating warnings as errors is the single highest-leverage toggle for code quality. It costs nothing. It catches real bugs. It enforces the discipline that separates professionals from hobbyists. If you are not doing this, you are choosing to ignore problems, and I will find out.

This reference covers every supported language. Read it. Apply it. Do not come back until your CI is red on warnings.

---

## Cross-Reference Table

| Language | Flag / Config | Where to Set | Gotchas |
|----------|--------------|--------------|---------|
| Python | `filterwarnings = ["error"]` | `[tool.pytest.ini_options]` in `pyproject.toml` | Add ignores for third-party warnings you cannot fix |
| Python | `python -W error` | CLI invocation for non-test code | Breaks some third-party libraries that emit warnings at import time |
| Go | N/A -- compiler has no warning level | Built-in | Unused imports and variables are already hard errors. Go got this right from the start. |
| Go | `issues-exit-code: 1` (default) | `.golangci.yml` | Verify you have not set it to `0` -- someone always tries |
| Rust | `RUSTFLAGS="-D warnings"` | CI environment variable | Do NOT put `#![deny(warnings)]` in source -- see deep-dive below |
| Rust | `cargo clippy -- -D warnings` | CI command | Covers clippy lints on top of compiler warnings |
| Swift | `-warnings-as-errors` | `swiftc` flag / `OTHER_SWIFT_FLAGS` | Applies to all Swift compiler warnings |
| Swift | `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES` | Xcode build settings (`xcconfig` or target settings) | Set per-target, not just at the project level |
| Swift | `strict: true` | `.swiftlint.yml` | Promotes SwiftLint warnings to errors; separate from compiler warnings |

---

## Python

### The Config

In `pyproject.toml`:

```toml
[tool.pytest.ini_options]
filterwarnings = [
    "error",
    # Third-party warnings you cannot fix go here.
    # Be specific. Name the module. Name the warning class. No blanket ignores.
    # "ignore::DeprecationWarning:some_third_party_lib",
]
```

For non-test code (scripts, CLI tools, application entry points):

```bash
python -W error your_script.py
```

Or set it in the environment:

```bash
export PYTHONWARNINGS=error
```

### Where to Set It

**Everywhere.** pytest config handles your test suite. The `-W error` flag or `PYTHONWARNINGS` env var handles everything else. In CI, set `PYTHONWARNINGS=error` as an environment variable so it covers any Python invocation that is not running through pytest.

```yaml
# GitHub Actions
env:
  PYTHONWARNINGS: error
```

### Gotchas

**Third-party warnings.** This is the one legitimate exception. Libraries you depend on will emit `DeprecationWarning`, `FutureWarning`, or worse. You cannot fix their code. You can ignore their specific warnings:

```toml
filterwarnings = [
    "error",
    "ignore::DeprecationWarning:sqlalchemy",
    "ignore::DeprecationWarning:pkg_resources",
]
```

The rules:
1. Every ignore must specify the module that emits the warning. No bare `"ignore::DeprecationWarning"` -- that hides your own deprecation warnings too.
2. Every ignore should have a comment explaining why it exists and a link to the upstream issue tracking the fix.
3. Audit these ignores quarterly. Libraries fix their warnings. Your ignore list should shrink over time, not grow.

**Import-time warnings.** Some libraries emit warnings when imported, before your code even runs. `python -W error` will crash on import. If this happens, you have two choices: pin the offending library to a version that does not warn, or add a targeted filter. Do not disable `-W error` entirely because one library misbehaves.

**`ResourceWarning` in tests.** Pytest fixtures that open files or sockets without proper cleanup will trigger `ResourceWarning`. This is not a false positive. This is a resource leak. Fix it.

### Why This Matters

Python's dynamic nature means the compiler catches almost nothing. Warnings are one of the few signals you get before runtime. Ignoring them is like unplugging a smoke detector because the beeping is annoying.

---

## Go

### The Config

Go does not have a warning level. The compiler refuses to compile code with unused imports or unused variables. This is the correct behavior, and every other language should be embarrassed that Go figured this out in 2009.

There is nothing to configure for the compiler. It is already doing the right thing.

For `golangci-lint`, the default `issues-exit-code` is `1`, which means lint violations fail the build. Verify someone has not sabotaged this:

```yaml
# .golangci.yml (v2 format — requires version: "2" at top level)
# Verify field paths against current golangci-lint v2 schema; config
# structure was reorganized between v2 releases.
version: "2"
run:
  issues-exit-code: 1  # This is the default. I am writing it explicitly
                        # because I do not trust you to leave defaults alone.
```

### Where to Set It

The compiler handles this universally. There is no toggle. There is no opt-out. This is the way.

For `golangci-lint`, the config lives in `.golangci.yml`. In CI:

```yaml
- name: Lint
  run: golangci-lint run --timeout=5m
```

No special flags needed. The exit code does the work.

### Gotchas

**`//nolint` directives.** Developers will try to suppress linter findings with `//nolint` comments. This is the Go equivalent of `# type: ignore` -- sometimes necessary, always suspicious. Require `//nolint` directives to specify which linter they suppress and why:

```go
//nolint:errcheck // Fire-and-forget logging; error is intentionally discarded
defer f.Close()
```

In `.golangci.yml`:

```yaml
# P3-023: v2 format uses linters.settings, not linters-settings
linters:
  settings:
    nolintlint:
      require-explanation: true
      require-specific: true
issues:
  exclude-use-default: false
```

This ensures no one can write a bare `//nolint` to silence everything. They must name the specific linter and explain themselves. To me. In writing.

**`-tags` and build constraints.** If your project uses build tags, make sure `golangci-lint` runs with the same tags or it will miss code in tagged files. This is a common CI blind spot.

### Why This Matters

Go's refusal to compile code with unused variables is routinely cited as one of the most annoying language decisions and also one of the best. It works because it is non-negotiable. There is no flag to disable it. There is no pragma to suppress it. The code does not compile. End of discussion.

The linter layer on top (`golangci-lint`) extends this philosophy to style, correctness, and performance. Keeping `issues-exit-code: 1` ensures lint violations get the same treatment as compiler errors: the build fails, the PR is blocked, and someone has to fix the problem instead of ignoring it.

---

## Rust

### The Config

In CI, set the environment variable:

```yaml
# GitHub Actions
env:
  RUSTFLAGS: "-D warnings"
```

For clippy specifically:

```yaml
- name: Clippy
  run: cargo clippy --all-targets --all-features -- -D warnings
```

In `Cargo.toml`, configure lint levels for clippy groups:

```toml
[lints.clippy]
all = "deny"
pedantic = "warn"
nursery = "warn"
# Do NOT enable restriction as a group. See SKILL.md for why.
```

With `RUSTFLAGS="-D warnings"` set in CI, the `pedantic = "warn"` and `nursery = "warn"` lines above are effectively promoted to errors. This is intentional. In your local development environment, they remain warnings -- visible but not blocking -- so you can iterate without friction. In CI, they block. This is the correct split.

### Where to Set It

**CI only.** This is critical. Do NOT put `#![deny(warnings)]` in your source code. Do NOT put it in `lib.rs`. Do NOT put it in `main.rs`. I will say this once more and then I will stop being polite about it.

`#![deny(warnings)]` in source code is a landmine. Here is what happens:

1. You write code. It compiles. No warnings. Life is good.
2. A new version of `rustc` ships. It adds a new lint. Your previously-clean code now has a warning.
3. Because you put `#![deny(warnings)]` in source, that warning is a hard error.
4. Your code no longer compiles. Nothing changed in your code. The compiler changed.
5. Your CI breaks. Your dependents' CIs break. Everyone downstream of you is blocked until you address a warning that did not exist when you wrote the code.

This is not hypothetical. This happens regularly. The Rust compiler adds new lints in every release. `#![deny(warnings)]` turns routine compiler upgrades into emergencies.

The correct approach: `RUSTFLAGS="-D warnings"` as a CI environment variable. This achieves the same "warnings are errors" behavior but is scoped to your CI pipeline. When a new compiler version adds a warning, your CI fails, you fix it on your schedule, and nobody downstream is affected. Your published crate compiles cleanly for everyone.

```yaml
# Correct: CI environment variable
env:
  RUSTFLAGS: "-D warnings"

# Correct: clippy flag
- run: cargo clippy -- -D warnings

# WRONG: Do not do this
# #![deny(warnings)]  <-- No. Stop. Put that down.
```

### Gotchas

**`#[allow(...)]` in source.** Sometimes you need to suppress a specific lint in a specific location. That is fine. Use the specific lint name:

```rust
#[allow(clippy::too_many_arguments)]
fn complex_but_necessary_function(/* ... */) { /* ... */ }
```

Never use `#[allow(warnings)]`. That defeats the entire purpose. If I catch you doing this, I will know.

**Feature flags and conditional compilation.** `RUSTFLAGS` applies to all crates in the workspace, including dependencies. If a dependency has warnings, your build fails. Use `--cap-lints warn` for dependencies (this is the default for `cargo build`, but verify it in your CI configuration).

**Nightly lints.** If you are using nightly Rust for `rustfmt` features, be aware that nightly may have lints that do not exist in stable. Pin your nightly version in CI or you will get surprise failures.

**`cargo clippy` vs `cargo check`.** Running `cargo clippy -- -D warnings` covers both compiler warnings and clippy lints. Running `cargo check` with `RUSTFLAGS="-D warnings"` covers only compiler warnings. Run both, or just run clippy with the flag, which is a superset.

### Why This Matters

Rust's compiler is one of the best warning systems ever built. Its suggestions are specific, actionable, and almost always correct. Ignoring them is like having a world-class building inspector on staff and then not reading the reports. The warnings exist because someone found a real class of bugs and wrote a lint to prevent them. Treat those warnings as errors in CI, fix them promptly, and your codebase will be measurably more correct than one that lets warnings accumulate.

The distinction between "warn locally, deny in CI" is not a compromise. It is the optimal configuration. Local development gets fast iteration with visible feedback. CI gets hard enforcement with no escape hatch. Both environments serve their purpose.

---

## Swift

### The Config

There are three independent layers, and you want all of them.

**1. Compiler warnings as errors:**

For SwiftPM projects, pass the flag to the Swift compiler:

```bash
swift build -Xswiftc -warnings-as-errors
swift test -Xswiftc -warnings-as-errors
```

For Xcode projects, set the build setting:

```
SWIFT_TREAT_WARNINGS_AS_ERRORS = YES
```

Or in an `.xcconfig` file:

```
// Warnings.xcconfig
SWIFT_TREAT_WARNINGS_AS_ERRORS = YES
GCC_TREAT_WARNINGS_AS_ERRORS = YES  // For any Objective-C bridging headers
```

**2. SwiftLint strict mode:**

In `.swiftlint.yml`:

```yaml
strict: true
opt_in_rules:
  - all
```

`strict: true` promotes SwiftLint warnings to errors, so any lint violation fails the build. This is separate from compiler warnings -- SwiftLint catches style and correctness issues the compiler does not care about.

**3. Swift 6 strict concurrency:**

```bash
swift build -strict-concurrency=complete
```

Or in Xcode:

```
SWIFT_STRICT_CONCURRENCY = complete
```

This enables full data-race safety checking. It will produce many warnings in existing code. That is the point. Every one of those warnings is a potential data race.

### Where to Set It

**Compiler warnings-as-errors:** Everywhere. Set it in the Xcode project or `xcconfig` so it applies to local builds and CI alike. Unlike Rust, Swift does not have the "new compiler version adds new warnings" problem to the same degree because Swift's warning additions tend to be gated behind language version flags.

**SwiftLint strict mode:** Everywhere. The `.swiftlint.yml` file lives in the repo and applies uniformly.

**Strict concurrency:** Start in CI only if you are migrating an existing codebase. For new projects, enable it everywhere from day one. Swift 6.2's "approachable concurrency" reduces false positives significantly, so if you are on Swift 6.2+, there is no excuse.

### Gotchas

**Xcode build settings hierarchy.** Xcode has project-level, target-level, and build-configuration-level settings. `SWIFT_TREAT_WARNINGS_AS_ERRORS` must be set at the target level or it can be overridden. Verify it is set for all targets, not just the main app target. Test targets, framework targets, extension targets -- all of them.

**Third-party dependencies.** If you use CocoaPods or checked-in dependencies, their warnings will also become errors. Use the `inhibit_all_warnings!` directive in your `Podfile`:

```ruby
platform :ios, '16.0'
inhibit_all_warnings!

target 'MyApp' do
  pod 'SomeLibrary'
end
```

For SwiftPM dependencies, compiler warnings in dependencies are not promoted to errors by default -- the flag applies only to your targets. Verify this is the case in your setup.

**Objective-C interop.** If your project has an Objective-C bridging header or mixed-language targets, set `GCC_TREAT_WARNINGS_AS_ERRORS = YES` as well. Objective-C warnings are a separate system from Swift warnings.

**CI runner considerations.** Swift builds require macOS runners with Xcode installed. macOS runners on GitHub Actions carry a 10x minute multiplier for private repos but are free for public repos. Budget accordingly. Do not skip warnings-as-errors to save CI minutes. That is a false economy.

### Why This Matters

Swift is a language that has invested heavily in compile-time safety: optionals, value types, the actor model, Sendable checking. Every one of those features produces warnings when misused. Treating those warnings as errors means you actually get the safety benefits Swift was designed to provide. Running Swift without warnings-as-errors is like buying a car with airbags and then disconnecting them.

---

## The Philosophy

Every language in this table has a mechanism for treating warnings as errors. Every one of them defaults to "off" because language designers are, apparently, optimists who believe developers will voluntarily fix warnings. They will not. I have been doing this long enough to know.

Here is what happens in a codebase without warnings-as-errors:

1. A warning appears. Someone says "I will fix it later."
2. Later never comes. A second warning appears.
3. Within six months, there are forty warnings. Nobody reads them. They are background noise.
4. Warning number forty-one is a genuine bug. Nobody notices because it is buried in forty warnings that everyone has learned to ignore.
5. The bug ships to production.

This is called "warning fatigue," and it is entirely preventable. The fix is simple: zero warnings, enforced by the build system, from day one. When a warning appears, it breaks the build. Someone fixes it immediately. The warning count stays at zero. Warning forty-one is impossible to miss because there is no warning one through forty to hide behind.

The cost of this discipline is occasional friction when upgrading compilers or dependencies that introduce new warnings. The benefit is a codebase where every warning is meaningful, every build failure is actionable, and no real bug hides behind a wall of ignored noise.

This is the single most impactful toggle for code quality. It costs nothing to enable. It catches real bugs. It enforces discipline automatically, without relying on code review or good intentions. Turn it on. Keep it on. Do not let anyone turn it off.

I will be checking.
