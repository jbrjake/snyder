# Go Configuration Reference

Read this file when setting up a Go project. Every directive here exists because someone, somewhere, shipped a bug that could have been caught by a machine. I was there for most of them.

---

## Formatting: gofumpt

Use `gofumpt`, not `gofmt`. This is not a suggestion.

`gofumpt` is a strict superset of `gofmt`. It produces everything `gofmt` produces, plus:

- **Grouped imports**: Separates standard library, third-party, and local imports into distinct blocks.
- **Removes unnecessary empty lines**: No more double-blank-line padding inside function bodies.
- **Composite literal formatting**: Consistent brace placement.
- **Removes redundant `return` in void functions**: Dead code. Gone.

```bash
go install mvdan.cc/gofumpt@latest

# Format a single file (PostToolUse hook)
gofumpt -w path/to/file.go

# CI check (verify without rewriting)
test -z "$(gofumpt -l .)"
```

Formatting debates are a waste of human cognition. `gofumpt` eliminates the debate entirely, and it eliminates it more thoroughly than `gofmt` does.

---

## Linting: golangci-lint Golden Config

The golden rule: start with everything on. Disable what you can justify.

### `.golangci.yml`

```yaml
version: "2"

linters:
  default: all
  disable:
    # --- Deprecated / replaced ---
    - exportloopref      # Unnecessary since Go 1.22 -- loop variable capture is fixed
    - execinquery        # Deprecated upstream, archived

    # --- Excessive false positives ---
    - wrapcheck          # Demands error wrapping at every return. Produces unreadable error chains
    - exhaustruct        # Requires every struct field. Kills the zero-value pattern
    - ireturn            # Forbids returning interfaces. Conflicts with standard library
    - varnamelen         # Minimum variable name length. Short names are idiomatic Go
    - depguard           # Bans imports. Enable when you have an actual import policy
    - nonamedreturns     # Named returns are useful for documentation and defer patterns
    - nlreturn           # Blank line before every return. Excessive even for me
    - wsl                # Whitespace zealotry. Conflicts with gofumpt
    - godox              # Flags TODOs. Track them in your issue tracker instead
    - paralleltest       # Forcing t.Parallel() into state-sharing tests causes flakiness
    - testpackage        # Black-box vs white-box testing -- both are fine
    - lll                # Line length. Let gofumpt handle formatting
    - funlen             # Function length. A line count is a terrible proxy for complexity
    - gochecknoglobals   # Bans globals. Loggers and metrics are globals everywhere
    - gomnd              # Replaced by mnd
    - mnd                # Magic numbers. `http.StatusOK` is not more readable than `200`
    - tagalign           # Aligns struct tags. Looks pretty, causes enormous churn
    - godot              # Periods at end of comments. Come on

  settings:
    errcheck:
      check-type-assertions: true
      check-blank: true
      exclude-functions:
        - (io.Closer).Close
        - (net/http.ResponseWriter).Write
    govet:
      enable:
        - shadow
    gocritic:
      enabled-tags:
        - diagnostic
        - style
        - performance
        - experimental
        - opinionated
    revive:
      rules:
        - name: unexported-return
          disabled: true
        - name: cognitive-complexity
          arguments: [20]
    cyclop:
      max-complexity: 15
    gocognit:
      min-complexity: 20
    nestif:
      min-complexity: 5
    exhaustive:
      default-signifies-exhaustive: true

issues:
  max-issues-per-linter: 0
  max-same-issues: 0
  exclude-dirs:
    - vendor
    - third_party
    - .git
  exclude-rules:
    - path: _test\.go
      linters:
        - dupl
        - gosec
        - forcetypeassert
    - path: _test\.go
      text: "dot-imports"
      source: '"github.com/onsi/ginkgo|github.com/onsi/gomega"'

output:
  sort-order:
    - linter
    - file
```

### Rationale for `default: all`

Every linter you don't run is a class of bug you've decided to accept. Starting with `all` forces you to look at each one and say "I understand what this catches, and I'm choosing not to catch it." That is fundamentally different from "I enabled the five linters I've heard of and hoped for the best."

---

## errcheck Deep Dive

Unchecked errors are the number one bug in Go code. Not "one of." Number one.

```go
// BUG: unchecked error
json.Unmarshal(data, &result)

// CORRECT:
if err := json.Unmarshal(data, &result); err != nil {
    return fmt.Errorf("unmarshaling response: %w", err)
}
```

### Configuration

```yaml
errcheck:
  check-type-assertions: true
  check-blank: true
  exclude-functions:
    - (io.Closer).Close
    - (net/http.ResponseWriter).Write
```

**`check-type-assertions: true`** -- A bare type assertion `val := someInterface.(ConcreteType)` panics at runtime if the type doesn't match. Always use the two-value form: `val, ok := someInterface.(ConcreteType)`.

**`check-blank: true`** -- Flags `_ = db.Close()`. This is a developer saying "I don't want to deal with this right now" and right now turns into forever.

**`exclude-functions`** -- `Close()` on a read-only file descriptor rarely fails. `ResponseWriter.Write` fails when the client is gone. These are genuinely safe to ignore.

---

## The go vet Shadow Analyzer

Variable shadowing is the second most common source of subtle Go bugs:

```go
func process(cfg *Config) error {
    result, err := fetchData(cfg)
    if err != nil {
        return err
    }
    if cfg.NeedsTransform {
        result, err := transform(result)  // BUG: shadows both result and err
        if err != nil {
            return err
        }
        log.Printf("transformed: %v", result)
    }
    return save(result)  // result is still un-transformed
}
```

The golden config enables it via golangci-lint:

```yaml
govet:
  enable:
    - shadow
```

Shadow bugs survive code review by senior engineers because `:=` vs `=` is a single character difference. Machines are optimized for single-character differences. Use the machine.

---

## Security: gosec

gosec catches SQL injection, command injection, hardcoded credentials, weak cryptography, path traversal.

```bash
go install github.com/securego/gosec/v2/cmd/gosec@latest
gosec -fmt json -out results.json ./...
```

### What gosec catches that other linters miss

| Rule | What It Catches |
|------|----------------|
| G101 | Hardcoded credentials |
| G201-G203 | SQL injection via string concatenation |
| G204 | Command injection via `exec.Command` with variables |
| G301-G307 | Insecure file permissions, path traversal |
| G401-G407 | Weak cryptography (MD5, SHA1, DES) |
| G501-G505 | Blocklisted imports (crypto/md5, net/http/cgi) |

Suppress false positives with inline comments:

```go
// #nosec G101 -- This is a test fixture, not a real credential
var testAPIKey = "sk-test-1234567890"
```

---

## Vulnerability Scanning: govulncheck

govulncheck performs call graph analysis -- it tells you not just "this dependency has a vulnerability" but "your code actually calls the vulnerable function."

```bash
go install golang.org/x/vuln/cmd/govulncheck@latest
govulncheck ./...
```

### Interpreting results

1. **Called** -- your code calls the vulnerable function. Fix immediately.
2. **Imported** -- package imported but vulnerable function not called. Update when practical.
3. **Required** -- module in dependency graph but package not imported. Lowest priority.

Only level 1 findings should block CI.

---

## Test Configuration

### The race detector

```bash
go test -race ./...
```

**Always enable this in CI.** Race conditions are non-deterministic, don't reproduce reliably, and corrupt data silently. The race detector has a 2-10x runtime cost, which is irrelevant in CI.

### Full CI test command

```bash
go test \
    -race \
    -count=1 \
    -coverprofile=coverage.out \
    -covermode=atomic \
    -timeout=300s \
    -shuffle=on \
    ./...
```

| Flag | Why |
|------|-----|
| `-count=1` | Disables test caching in CI. Every test actually runs |
| `-covermode=atomic` | Required with `-race`. Counts executions, not just line hits |
| `-timeout=300s` | Fail fast if a test hangs. Default 10min is too generous |
| `-shuffle=on` | Randomize test order. Tests that pass only in order have hidden state |

### Table-driven tests

```go
func TestParseConfig(t *testing.T) {
    tests := []struct {
        name    string
        input   string
        want    *Config
        wantErr bool
    }{
        {
            name:  "valid config",
            input: `{"port": 8080, "host": "localhost"}`,
            want:  &Config{Port: 8080, Host: "localhost"},
        },
        {
            name:    "invalid json",
            input:   `{not json}`,
            wantErr: true,
        },
    }

    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            got, err := ParseConfig([]byte(tt.input))
            if (err != nil) != tt.wantErr {
                t.Errorf("ParseConfig() error = %v, wantErr %v", err, tt.wantErr)
                return
            }
            if !tt.wantErr && !reflect.DeepEqual(got, tt.want) {
                t.Errorf("ParseConfig() = %v, want %v", got, tt.want)
            }
        })
    }
}
```

Adding a test case is adding a struct literal. The friction approaches zero, which means more cases get written.

---

## Quick Reference: Hook Commands

| Hook | Command | Notes |
|------|---------|-------|
| PostToolUse format | `gofumpt -w <file>` | Silent, always exit 0 |
| PostToolUse lint | `golangci-lint run --fast <file>` | Inform via additionalContext |
| Stop gate | `golangci-lint run ./... && go test -race -count=1 ./...` | Block on failure |
| CI lint | `golangci-lint run ./...` | Full suite, no `--fast` |
| CI security | `gosec ./... && govulncheck ./...` | Both tools |
| CI test | `go test -race -count=1 -coverprofile=coverage.out -covermode=atomic -shuffle=on ./...` | Everything on |

Every rule in this document exists because I watched someone learn it the hard way. You can learn it the hard way too, if you prefer. I'll be here when you get back.
