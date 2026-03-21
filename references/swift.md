# Swift Configuration Reference

Swift is the language that promised memory safety and then introduced a concurrency model that lets you build data races with `async let` if you squint wrong. I have watched senior engineers spend entire sprints chasing Sendable conformance errors that turned out to be false positives. Swift's tooling ecosystem is fractured, under-documented, and changing underneath you every WWDC. None of this is an excuse for shipping sloppy code.

---

## SwiftLint

### `.swiftlint.yml`

```yaml
opt_in_rules:
  - all

strict: true

disabled_rules:
  - explicit_acl            # internal-by-default is correct for app targets
  - explicit_top_level_acl  # same problem, scoped to top-level
  - explicit_type_interface # Swift's type inference is a strength, not a weakness
  - missing_docs            # produces floods of placeholder comments worse than no docs
  - file_types_order        # arbitrary ordering, conflicts with logical grouping
  - type_contents_order     # same problem
  - no_magic_numbers        # false-positive rate makes it useless
  - indentation_width       # conflicts with formatters -- let the formatter own indentation
  - prefixed_toplevel_constant # Obj-C convention with no place in Swift
  - required_deinit         # useful for frameworks, harmful for simple data holders
  - conditional_returns_on_newline # conflicts with `guard let x = x else { return }`

type_body_length:
  warning: 250
  error: 400

file_length:
  warning: 500
  error: 1000

function_body_length:
  warning: 40
  error: 80

cyclomatic_complexity:
  warning: 10
  error: 20

identifier_name:
  min_length:
    warning: 2
    error: 1
  max_length:
    warning: 50
    error: 60
  excluded:
    - id
    - x
    - y
    - z
    - i
    - j
    - k

excluded:
  - .build
  - DerivedData
  - Pods
  - Carthage
  - .swiftpm
  - "*/Generated"
```

`opt_in_rules: [all]` with `strict: true` means every rule is active and every warning is an error. A warning that does not fail the build is a warning that gets ignored. I have seen projects with 400+ SwiftLint warnings. With `strict: true`, either you fix the violation or you disable the rule. No third option.

---

## Formatting: swift-format vs SwiftFormat

| Criterion | Apple's `swift-format` | Lockwood's `SwiftFormat` |
|-----------|----------------------|------------------------|
| Configuration | Small (by design) | Large (200+ options) |
| Philosophy | Formatter decides, you comply | Highly configurable |
| Integration | Ships with Swift toolchain | Third-party install |
| Speed | Fast | Fast |

**Recommendation:** Apple's `swift-format`. The fewer configuration options, the fewer arguments. Pick it, enforce it, move on.

**Never use both.** They will fight each other.

### Apple's swift-format

```bash
brew install swift-format

# Format in place
swift-format format -i -r Sources/ Tests/

# Check without modifying (CI)
swift-format lint -r Sources/ Tests/
```

### Lockwood's SwiftFormat

```bash
brew install swiftformat

# Format in place
swiftformat Sources/ Tests/

# Dry run (CI)
swiftformat --lint Sources/ Tests/
```

---

## Swift 6 Language Mode and Strict Concurrency

Swift 6 enforces data-race safety at the type level. This is the compiler refusing to build your code until you prove concurrent access patterns are safe.

### Enabling

**In `Package.swift`:**

```swift
// Migration path: enable as warnings first
.target(
    name: "MyLibrary",
    swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency"),
        // When clean: .swiftLanguageMode(.v6),
    ]
)
```

**In Xcode:** `SWIFT_STRICT_CONCURRENCY = complete`

**CLI:** `swift build -Xswiftc -strict-concurrency=complete`

### Common Migration Issues

**1. "Stored property of Sendable-conforming class is mutable"**

```swift
// Before:
class UserCache: Sendable {
    var users: [String: User] = [:]  // Error
}
// After:
actor UserCache {
    var users: [String: User] = [:]  // Fine -- actor-isolated
}
```

**2. "Capture of non-sendable type in @Sendable closure"**

Make the type `Sendable` (if thread-safe) or use an actor.

**3. "Main actor-isolated property can not be referenced from non-isolated context"**

Use `await MainActor.run { ... }` or mark the function `@MainActor`.

**4. "Static property is not concurrency-safe"**

```swift
// Fix options:
static let apiBaseURL = "..."                    // Make it let
@MainActor static var apiBaseURL = "..."         // Isolate it
nonisolated(unsafe) static var apiBaseURL = "..."  // You're on your own
```

### Migration Strategy

1. Start with `-strict-concurrency=complete` as warnings
2. Fix module by module, starting with leaf modules
3. Adopt actors for shared mutable state
4. Use `@unchecked Sendable` sparingly -- every one is a potential invisible data race
5. When clean, flip to `.swiftLanguageMode(.v6)`

---

## Swift 6.2 and Approachable Concurrency

Swift 6.2 reduces false positives from strict concurrency checking:

- **`sending` parameter convention** -- pass non-Sendable values across isolation boundaries when the compiler can prove the caller gives up access
- **`nonisolated(nonsending)` functions** -- non-isolated async functions inherit caller's isolation by default
- **Improved `Sendable` inference** for closures
- **Relaxed rules for global/static `let` constants**

If you tried Swift 6.0 strict concurrency and gave up because of false positives, Swift 6.2 is worth another attempt. Do not use these improvements as an excuse to skip strict concurrency.

---

## Warnings as Errors

### `SWIFT_TREAT_WARNINGS_AS_ERRORS`

**In Xcode:** Build Settings > "Treat Warnings as Errors" > `YES` (set per-target — target-level overrides take precedence over project-level)

**In `Package.swift`:**

```swift
swiftSettings: [
    .unsafeFlags(["-warnings-as-errors"]),
]
```

Note: `.unsafeFlags` prevents a package from being used as a dependency. For distributable packages, enforce in CI only:

```bash
swift build -Xswiftc -warnings-as-errors
swift test -Xswiftc -warnings-as-errors
```

**For Obj-C interop:** Also set `GCC_TREAT_WARNINGS_AS_ERRORS = YES`.

---

## Periphery for Dead Code Detection

```bash
brew install peripherytools/periphery/periphery
```

### `.periphery.yml`

```yaml
project_type: spm
targets:
  - MyLibrary
  - MyApp
retain_objc_accessible: true
format: xcode
```

```bash
# Full scan
periphery scan

# CI: fail if dead code found
periphery scan --strict
```

Periphery uses static analysis and cannot trace dynamic dispatch or SwiftUI previews. Use `// periphery:ignore` surgically for known-live dynamic code.

---

## SPM Test Configuration

```bash
# Test with coverage
swift test --enable-code-coverage --parallel

# Extract coverage
BIN=$(swift build --show-bin-path)
xcrun llvm-cov report \
  "$BIN/MyPackagePackageTests" \
  -instr-profile .build/debug/codecov/default.profdata \
  -ignore-filename-regex='\.build|Tests'
```

Binary naming follows `<PackageName>PackageTests`. Get this wrong and you will stare at "no such file" errors.

---

## Xcode Project Settings for Maximum Strictness

| Setting | Value | Why |
|---------|-------|-----|
| `SWIFT_TREAT_WARNINGS_AS_ERRORS` | `YES` | Warnings are bugs you haven't acknowledged yet |
| `GCC_TREAT_WARNINGS_AS_ERRORS` | `YES` | Covers Obj-C and C code |
| `SWIFT_STRICT_CONCURRENCY` | `complete` | Full concurrency checking |
| `CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING` | `YES_ERROR` | Subtle memory bug |
| `CLANG_WARN_COMMA` | `YES_ERROR` | Comma operator misuse |
| `CLANG_WARN_ENUM_CONVERSION` | `YES_ERROR` | Implicit enum conversions |
| `CLANG_WARN_STRICT_PROTOTYPES` | `YES_ERROR` | Functions without parameter types |
| `CLANG_WARN_UNGUARDED_AVAILABILITY` | `YES_ERROR` | API availability violations |
| `CLANG_WARN_UNREACHABLE_CODE` | `YES_ERROR` | Dead code |
| `GCC_WARN_ABOUT_RETURN_TYPE` | `YES_ERROR` | Missing return statements |
| `GCC_WARN_UNINITIALIZED_AUTOS` | `YES_AGGRESSIVE` | Aggressive uninitialized variable detection |

### Sanitizers

- **Thread Sanitizer (TSan):** `swift test --sanitize=thread` -- detects data races at runtime
- **Address Sanitizer (ASan):** `swift test --sanitize=address` -- detects memory errors

You cannot enable ASan and TSan simultaneously. Run them as separate CI jobs.

---

## Complete CI Workflow

```yaml
name: Swift Quality Gate
on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read

concurrency:
  group: "${{ github.workflow }}-${{ github.ref }}"
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' && github.ref != 'refs/heads/master' }}

jobs:
  format:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - run: swift-format lint -r Sources/ Tests/ --strict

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
      - run: swift build -Xswiftc -warnings-as-errors
      - run: swift test --enable-code-coverage --parallel -Xswiftc -warnings-as-errors

  dead-code:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - run: brew install peripherytools/periphery/periphery
      - run: periphery scan --strict

  thread-sanitizer:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
      - run: swift test --sanitize=thread
```

Every tool in this list exists because I have seen the bug it prevents ship to production. Not in hypothetical scenarios. In real codebases, maintained by competent engineers, who thought they did not need the tool. They were wrong. You will be too, unless you set this up now.
