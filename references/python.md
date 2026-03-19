# Python Configuration Reference

This is Snyder's complete Python configuration reference. Every config block below is ready to paste into `pyproject.toml` or its respective config file. If you are setting up a Python project and you deviate from what follows, you had better have a reason, and "I didn't feel like it" is not a reason.

---

## Ruff

Ruff replaces flake8, isort, pyflakes, pycodestyle, pydocstyle, pylint, bandit, and about a dozen other tools you used to run separately and poorly. One tool. One config. No excuses.

### Formatting

```toml
[tool.ruff]
line-length = 88
target-version = "py312"

[tool.ruff.format]
docstring-code-format = true
docstring-code-line-length = 72
```

### Linting

```toml
[tool.ruff.lint]
select = ["ALL"]
ignore = [
    # --- Conflicting rules (these contradict each other; pick one side) ---
    "D203",    # one-blank-line-before-class -- conflicts with D211 (no-blank-line-before-class)
    "D212",    # multi-line-summary-first-line -- conflicts with D213 (multi-line-summary-second-line)
    "COM812",  # missing-trailing-comma -- conflicts with ruff's formatter
    "ISC001",  # single-line-implicit-string-concatenation -- conflicts with ruff's formatter

    # --- Rules that fight the formatter ---
    "E501",    # line-too-long -- the formatter handles this; linting it too causes noise

    # --- Intentionally relaxed ---
    "ANN101",  # missing-type-self -- deprecated in ruff >=0.6.0, annotating `self` is pointless
    "ANN102",  # missing-type-cls -- same story for `cls`
]
```

#### Why `select = ["ALL"]`

Because the alternative is maintaining a hand-curated list that grows stale the moment you stop paying attention. `select = ["ALL"]` means every new rule ruff adds is automatically active. You get stricter over time without lifting a finger.

#### The Conflicting Rules

| Ignored | Kept | Why |
|---------|------|-----|
| `D203` (blank line before class docstring) | `D211` (no blank line) | D211 matches Google and NumPy conventions |
| `D212` (summary on first line) | `D213` (summary on second line) | D213 matches Google style |
| `COM812` (missing trailing comma) | Formatter handles it | Let the formatter win |
| `ISC001` (implicit string concatenation) | Formatter handles it | Same story |

#### Per-File Ignores

```toml
[tool.ruff.lint.per-file-ignores]
"tests/**/*.py" = [
    "S101",    # assert -- yes, tests use assert. That is what tests do.
    "PLR2004", # magic-value-comparison -- tests compare against literal values. Obviously.
    "D100",    # missing module docstring
    "D103",    # missing function docstring -- test function names ARE the documentation
    "ANN201",  # missing return type -- test functions return None. Always.
]
"conftest.py" = ["D100", "D103"]
```

#### Additional Config

```toml
[tool.ruff.lint.pydocstyle]
convention = "google"

[tool.ruff.lint.isort]
required-imports = ["from __future__ import annotations"]
known-first-party = ["your_package_name"]
combine-as-imports = true

[tool.ruff.lint.flake8-builtins]
builtins-ignorelist = ["id"]
```

---

## Mypy

```toml
[tool.mypy]
strict = true
warn_unreachable = true
disallow_any_generics = true
disallow_untyped_defs = true
disallow_untyped_calls = true
disallow_incomplete_defs = true
disallow_untyped_decorators = true
no_implicit_optional = true
warn_redundant_casts = true
warn_unused_ignores = true
warn_return_any = true
warn_unused_configs = true
show_error_codes = true
enable_error_code = [
    "ignore-without-code",
    "redundant-cast",
    "truthy-bool",
    "truthy-iterable",
    "unused-awaitable",
]
```

### Key Flags

| Flag | Why |
|------|-----|
| `disallow_untyped_defs` | Unannotated functions are invisible to the type checker |
| `disallow_any_generics` | Bare `list` tells you nothing. `list[int]` tells you everything |
| `warn_unreachable` | If mypy can prove a branch is unreachable, something is wrong |
| `warn_return_any` | A function returning `Any` is a type-checking black hole |
| `no_implicit_optional` | `x: str = None` hides that the value can be `None` |
| `enable_error_code = ["ignore-without-code"]` | Requires `# type: ignore[specific-code]` instead of bare `# type: ignore` |
| `enable_error_code = ["unused-awaitable"]` | Forgetting `await` on an async call is the async equivalent of unchecked errors in Go |

### Per-Module Overrides

```toml
[[tool.mypy.overrides]]
module = [
    "some_untyped_library.*",
    "another_legacy_dep.*",
]
disallow_untyped_calls = false
ignore_missing_imports = true
```

List specific modules. Do not set `ignore_missing_imports = true` globally. That defeats the purpose of having a type checker.

---

## Pyright

Alternative/complement to mypy. Faster (TypeScript-based), better inference, built into VS Code via Pylance.

```toml
[tool.pyright]
typeCheckingMode = "strict"
reportMissingTypeStubs = "warning"
reportUnnecessaryTypeIgnoreComment = "error"
reportUnusedImport = "error"
reportUnusedVariable = "error"
reportPrivateUsage = "error"
reportDeprecated = "error"
reportConstantRedefinition = "error"
reportDuplicateImport = "error"
reportUntypedBaseClass = "error"
pythonVersion = "3.12"
pythonPlatform = "All"
```

### Mypy vs Pyright

| Concern | Mypy | Pyright |
|---------|------|---------|
| Speed | Slower (Python-based, has daemon mode) | Fast (TypeScript-based) |
| VS Code integration | Via plugin | Built-in via Pylance |
| Strictness | Strict mode is well-understood | Catches different edge cases |
| CI recommendation | Use mypy if you pick one | Use pyright if your team uses VS Code heavily |

They are complementary. Running both is defense in depth.

---

## Pytest

```toml
[tool.pytest.ini_options]
testpaths = ["tests"]
filterwarnings = ["error"]
addopts = [
    "--strict-markers",
    "--strict-config",
    "-ra",
    "--cov",
    "--cov-report=term-missing",
    "--cov-report=html",
    "--no-header",
]
xfail_strict = true
timeout = 30
```

### Coverage

```toml
[tool.coverage.run]
source = ["your_package_name"]
branch = true
parallel = true

[tool.coverage.report]
fail_under = 80
show_missing = true
skip_empty = true
exclude_lines = [
    "pragma: no cover",
    "def __repr__",
    "if TYPE_CHECKING:",
    "if __name__ == .__main__.",
    "@(abc\\.)?abstractmethod",
    "raise NotImplementedError",
    "\\.\\.\\.",
]
```

### Why These Settings

| Setting | Why |
|---------|-----|
| `filterwarnings = ["error"]` | Warnings are bugs that have not matured yet |
| `--strict-markers` | Typos in marker names silently create new markers instead of failing |
| `--strict-config` | Invalid config keys are silently ignored by default |
| `xfail_strict = true` | Tests marked `xfail` must actually fail. Stale markers are lies |
| `branch = true` | Line coverage alone will report "100% covered" when half the logic paths are untested |
| `fail_under = 80` | This is the floor, not the ceiling. Ratchet up. Never down. |

### Recommended Plugins

```
pytest-cov          # Coverage reporting
pytest-xdist        # Parallel test execution with -n auto
pytest-randomly     # Randomize test order to catch hidden state dependencies
pytest-timeout      # Kill tests that hang (default: 30 seconds per test)
```

---

## Security

### Ruff S Rules vs Bandit

With `select = ["ALL"]`, ruff's S rules cover most of bandit's checks: `S101` (assert), `S102` (exec), `S105-S107` (hardcoded secrets), `S301` (pickle), `S311` (pseudo-random for crypto), `S324` (insecure hashes), `S506` (unsafe YAML), `S608` (SQL injection).

**Do you still need standalone bandit?** In most cases, no. Run standalone bandit only if you need custom bandit plugins.

### pip-audit

```bash
pip-audit --strict --require-hashes
```

Checks installed dependencies against PyPI's vulnerability feed and the OSV database. Run it in CI, not in pre-commit hooks.

---

## Pre-commit Hooks

```yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.9.10
    hooks:
      - id: ruff
        args: [--fix, --exit-non-zero-on-fix]
      - id: ruff-format

  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v5.0.0
    hooks:
      - id: check-toml
      - id: check-yaml
        args: [--unsafe]
      - id: check-merge-conflict
      - id: check-added-large-files
        args: [--maxkb=500]
      - id: end-of-file-fixer
      - id: trailing-whitespace
      - id: debug-statements
      - id: detect-private-key

  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.24.0
    hooks:
      - id: gitleaks
```

### Mypy in Pre-commit

Mypy needs access to your project's dependencies and type stubs. In pre-commit's isolated virtualenv, it can't see installed packages. **Run ruff in pre-commit (fast, no dependencies needed). Run mypy in CI (needs the full environment).** This matches "shift left but verify right."

---

## Complete Minimal pyproject.toml

```toml
[project]
requires-python = ">=3.12"

[tool.ruff]
line-length = 88
target-version = "py312"

[tool.ruff.format]
docstring-code-format = true
docstring-code-line-length = 72

[tool.ruff.lint]
select = ["ALL"]
ignore = ["D203", "D212", "COM812", "ISC001", "E501", "ANN101", "ANN102"]

[tool.ruff.lint.per-file-ignores]
"tests/**/*.py" = ["S101", "PLR2004", "D100", "D103", "ANN201"]
"conftest.py" = ["D100", "D103"]

[tool.ruff.lint.pydocstyle]
convention = "google"

[tool.ruff.lint.isort]
required-imports = ["from __future__ import annotations"]
known-first-party = ["your_package_name"]
combine-as-imports = true

[tool.ruff.lint.flake8-builtins]
builtins-ignorelist = ["id"]

[tool.mypy]
strict = true
warn_unreachable = true
disallow_any_generics = true
show_error_codes = true
enable_error_code = ["ignore-without-code", "redundant-cast", "truthy-bool", "truthy-iterable", "unused-awaitable"]

[tool.pyright]
typeCheckingMode = "strict"
pythonVersion = "3.12"

[tool.pytest.ini_options]
testpaths = ["tests"]
filterwarnings = ["error"]
addopts = ["--strict-markers", "--strict-config", "-ra", "--cov", "--cov-report=term-missing", "--no-header"]
xfail_strict = true
timeout = 30

[tool.coverage.run]
source = ["your_package_name"]
branch = true
parallel = true

[tool.coverage.report]
fail_under = 80
show_missing = true
skip_empty = true
exclude_lines = ["pragma: no cover", "def __repr__", "if TYPE_CHECKING:", "if __name__ == .__main__.", "@(abc\\.)?abstractmethod", "raise NotImplementedError", "\\.\\.\\."]
```

Replace `"your_package_name"` with your actual package name. Snyder will not remind you again.
