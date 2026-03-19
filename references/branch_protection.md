# Branch Protection and GitHub Rulesets

I have personally watched a production database get wiped because an admin pushed directly to `main` with the justification "it's just a config change." It was not just a config change. It is never just a config change.

This reference covers every setting you need to make your default branch untouchable by humans, including the humans who think the rules don't apply to them. Especially those humans.

---

## Rulesets vs Legacy Branch Protection Rules

GitHub offers two systems for protecting branches. One of them has a future. The other is on life support.

**Legacy Branch Protection Rules** have been around since 2017. They work. They are also limited: they apply per-branch, they can only target branches (not tags), they have a clunky UI, and the bypass model is all-or-nothing for repository admins. GitHub has stopped adding features to them.

**Repository Rulesets** (GA since 2023) are the replacement. They support:

- Multiple rulesets that layer and compose (e.g., one for `main`, another for `release/*`)
- Tag protection (not just branches)
- Organization-level rulesets that apply across all repos
- Granular bypass permissions (specific teams or apps, not just "admins")
- Import/export as JSON for version control
- Evaluation mode ("Evaluate" status) to test rules before enforcing them
- `push` rulesets that restrict who can push, not just who can merge

**Recommendation:** Use rulesets for any new project. Use legacy branch protection only if your organization hasn't migrated yet and you need something today that works with existing tooling. If you have legacy rules, migrate them -- GitHub provides a one-click import path under Settings > Rules > Rulesets > "Import a ruleset."

---

## Required Status Checks

Every CI job that gates merge quality must be listed as a required status check. If it's not in the list, it's decorative. Decorative CI is worse than no CI because it gives the illusion of safety.

### Listing Your CI Job Names

The status check name is the **job key** from your GitHub Actions workflow, not the workflow file name. If your workflow looks like this:

```yaml
jobs:
  format-check:
    name: "Format Check"
  lint:
    name: "Lint"
  type-check:
    name: "Type Check"
  test:
    name: "Test Suite"
  security-scan:
    name: "Security Scan"
```

Then you need to add all five as required status checks. The check name GitHub uses is the `name:` field if present, otherwise the job key. In the example above, you'd add: `Format Check`, `Lint`, `Type Check`, `Test Suite`, `Security Scan`.

To see the exact names GitHub has recorded, query the API:

```bash
# List all check runs for the most recent commit on main
gh api repos/{owner}/{repo}/commits/main/check-runs --jq '.check_runs[].name'
```

### "Require Branches to Be Up to Date"

This setting exists because of merge skew, and merge skew has ruined more releases than most people realize.

Here is the scenario: PR A passes CI against `main` at commit `abc123`. PR B also passes CI against `main` at commit `abc123`. Both are green. PR A merges. Now `main` is at `def456`. PR B is still green from its earlier run, so someone merges it -- but PR B was never tested against `def456`. If PR A and PR B touch the same code, the result is broken `main` with two green checkmarks.

**"Require branches to be up to date before merging"** forces every PR to re-run CI after the base branch advances. It is slower. It is annoying when you have many PRs open. It is correct.

The trade-off is real: in high-velocity repos with 20+ PRs per day, this creates a serialization bottleneck. That is what merge queues solve (see below). For most teams, the bottleneck is acceptable and the alternative -- broken `main` -- is not.

---

## Do Not Allow Bypassing

This is the setting that separates serious engineering organizations from ones playing dress-up.

Every system that allows admins to bypass protection rules will eventually be bypassed by an admin. The justification follows a predictable script:

1. "It's just this once."
2. "It's an emergency."
3. "CI is flaky and I know this change is safe."
4. "I'm the CTO, I wrote this code, I don't need a review."

Every single one of these is wrong. Number 3 is the most dangerous because it sounds reasonable. If CI is flaky, fix CI. Do not merge around it. The moment you establish the precedent that flaky CI is an acceptable reason to bypass, you have established that CI is optional, and optional CI is no CI at all.

**In a ruleset:** When creating the ruleset, under "Bypass list," leave it empty. Or, if you must grant bypass to a deployment bot, add only the specific GitHub App -- never a human user, never an admin role, never "Repository admin."

**In legacy branch protection:** Check "Do not allow bypassing the above settings." This checkbox specifically prevents repository admins from bypassing the rules. Without it, any admin can force-merge.

**Via the API (legacy):**

```bash
gh api repos/{owner}/{repo}/branches/main/protection \
  --method PUT \
  --field 'enforce_admins=true' \
  --field 'required_status_checks[strict]=true' \
  --field 'required_status_checks[contexts][]=Format Check' \
  --field 'required_status_checks[contexts][]=Lint' \
  --field 'required_status_checks[contexts][]=Type Check' \
  --field 'required_status_checks[contexts][]=Test Suite' \
  --field 'required_pull_request_reviews[required_approving_review_count]=1' \
  --field 'required_pull_request_reviews[dismiss_stale_reviews]=true' \
  --field 'required_pull_request_reviews[require_code_owner_reviews]=true' \
  --field 'restrictions=null'
```

The `enforce_admins=true` field is the one that matters. It is `false` by default. Whoever chose that default has a lot to answer for.

---

## Require Signed Commits

Signed commits prove that the person who made the commit is who they claim to be. Without signing, anyone with write access can set `user.name` and `user.email` to anything and impersonate another developer. This is not theoretical. It has happened.

### GPG Signing

The traditional approach. Works everywhere, supported by GitHub since the beginning.

```bash
# Generate a GPG key (use your GitHub-associated email)
gpg --full-generate-key

# List your keys to get the key ID
gpg --list-secret-keys --keyid-format=long

# Export the public key and add it to GitHub
gpg --armor --export 3AA5C34371567BD2

# Configure git to use it
git config --global user.signingkey 3AA5C34371567BD2
git config --global commit.gpgsign true
git config --global tag.gpgsign true
```

**Pros:** Universal support, well-understood trust model, works with hardware keys (YubiKey).
**Cons:** Key management is painful. Expiration, revocation, and distribution are all manual.

### SSH Signing

Available since Git 2.34 and GitHub support since 2022. Uses your existing SSH key.

```bash
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/id_ed25519.pub
git config --global commit.gpgsign true
git config --global tag.gpgsign true
```

**Recommendation:** Use SSH signing for new setups. It is simpler, developers are more likely to actually do it, and a signing requirement that nobody follows is not a requirement.

---

## CODEOWNERS File

A `CODEOWNERS` file auto-assigns reviewers based on which files a PR touches. It is the difference between "someone should probably review this" and "the person who actually knows this code must review this."

Place the file at `.github/CODEOWNERS`:

```
# Default owner for everything (catch-all, listed first)
*                       @your-org/engineering

# Language-specific ownership
*.py                    @your-org/python-team
*.go                    @your-org/go-team
*.rs                    @your-org/rust-team
*.swift                 @your-org/ios-team

# Critical files that need senior review
Cargo.toml              @your-org/tech-leads
go.mod                  @your-org/tech-leads
pyproject.toml          @your-org/tech-leads

# CI and security configs -- these are attack surfaces
.github/workflows/      @your-org/security-team @your-org/tech-leads
.github/CODEOWNERS      @your-org/tech-leads
```

Later patterns override earlier ones. Put the catch-all `*` first.

### Protecting the CODEOWNERS File Itself

Add a line that requires senior review for changes to CODEOWNERS:

```
.github/CODEOWNERS      @your-org/tech-leads
```

Then enable "Require review from Code Owners" in branch protection. This creates circular protection: the CODEOWNERS file requires approval from tech leads, and tech leads are defined by the CODEOWNERS file. This is not a bug. This is the point.

---

## Merge Queue

The merge queue solves the serialization bottleneck that "Require branches to be up to date" creates.

### The Problem (TOCTOU Race)

Without a merge queue, "Require branches to be up to date" means:

1. PR A updates its branch, CI runs, passes, merges.
2. PR B is now out of date. Developer clicks "Update branch." CI runs again. Passes. Merges.
3. PR C is now out of date. Repeat.

With 10 PRs ready to merge, this is 10 sequential CI runs. If CI takes 15 minutes, that's 2.5 hours to merge 10 PRs that were all independently green.

### The Solution

A merge queue batches PRs together, creates a temporary merge commit that combines them, runs CI once on the combined result, and fast-forward merges the batch if CI passes. If CI fails, it bisects to find the failing PR, removes it, and retries the rest.

**Critical:** Your CI workflow needs to trigger on merge queue events:

```yaml
on:
  pull_request:
  merge_group:
    types: [checks_requested]
```

Without the `merge_group` trigger, your CI won't run on merge queue entries, and they will sit forever waiting for status checks that never come.

### Limitations

- Organization-owned repos on Team/Enterprise plans only
- Does not support cross-repository dependencies
- If a PR near the front fails, all subsequent groups must be retested

---

## Required Reviews

### Minimum Review Count

Set this to at least 1. For critical repositories, consider 2.

### Dismiss Stale Reviews

When enabled, pushing new commits to a PR dismisses all existing approvals. Without this, a developer can get approved, push a new commit that adds whatever they want, and merge with the stale approval still attached. This is not a hypothetical attack. This is a Tuesday.

### Require Review from Code Owners

At least one approval must come from a code owner for each file changed. This prevents the pattern where two junior developers rubber-stamp each other's PRs to code paths they've never touched.

---

## Linear History

Merge commits are noise. They add no information, they clutter `git log`, they make `git bisect` harder, and they create a history that looks like a plate of spaghetti.

**Recommendation:** Squash merge. It produces a clean history regardless of developer discipline. Each commit corresponds to one logical change (the PR). Easy to revert -- `git revert <sha>` undoes an entire feature.

---

## Step-by-Step Setup

### Rulesets (Recommended)

1. Settings > Rules > Rulesets > "New branch ruleset"
2. **Ruleset name:** `Protect main`
3. **Enforcement status:** Active
4. **Bypass list:** Leave empty
5. **Target branches:** `main` (and `release/*` if applicable)
6. **Branch rules -- enable all:**
   - Restrict deletions
   - Require linear history
   - Require signed commits (if applicable)
   - Require a pull request before merging (1 approval, dismiss stale, require code owners)
   - Require status checks to pass (require up to date, add each CI job name)
   - Require merge queue (if on Team/Enterprise plan)
   - Block force pushes

**Via `gh api`:**

```bash
gh api repos/{owner}/{repo}/rulesets \
  --method POST \
  --input - <<'EOF'
{
  "name": "Protect main",
  "target": "branch",
  "enforcement": "active",
  "conditions": {
    "ref_name": {
      "include": ["refs/heads/main"],
      "exclude": []
    }
  },
  "bypass_actors": [],
  "rules": [
    { "type": "deletion" },
    { "type": "required_linear_history" },
    { "type": "required_signatures" },
    { "type": "non_fast_forward" },
    {
      "type": "pull_request",
      "parameters": {
        "required_approving_review_count": 1,
        "dismiss_stale_reviews_on_push": true,
        "require_code_owner_review": true,
        "require_last_push_approval": true
      }
    },
    {
      "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": true,
        "required_status_checks": [
          { "context": "Format Check" },
          { "context": "Lint" },
          { "context": "Type Check" },
          { "context": "Test Suite" },
          { "context": "Security Scan" }
        ]
      }
    }
  ]
}
EOF
```

### Verifying Your Configuration

```bash
# For rulesets
gh api repos/{owner}/{repo}/rulesets --jq '.[].name'

# For legacy branch protection
gh api repos/{owner}/{repo}/branches/main/protection

# Check for CODEOWNERS errors
gh api repos/{owner}/{repo}/codeowners/errors
```

Then test it. Create a branch, make a trivial change, open a PR, and try to merge it without meeting the requirements. If it lets you, something is wrong. Fix it before you trust it.

---

## Summary of Non-Negotiable Settings

| Setting | Value | Why |
|---------|-------|-----|
| Required status checks | All CI job names | CI that doesn't gate merges is decoration |
| Require branches to be up to date | Yes | Prevents merge skew |
| Minimum reviews | 1 | Someone besides the author must look |
| Dismiss stale reviews | Yes | Prevents post-approval smuggling |
| Require code owner review | Yes | The right person must look |
| Do not allow bypassing | Yes | Rules are for everyone or no one |
| Require linear history | Yes | Merge commits are noise |
| Block force pushes | Yes | History is immutable |

Everything else is situational. This table is not.
