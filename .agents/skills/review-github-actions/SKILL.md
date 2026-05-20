---
name: review-github-actions
description: Deep code review skill for GitHub Actions workflows. Checks for security, efficiency, caching, secrets handling, and workflow structure. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to .github/workflows/ or any GitHub Actions configurations. Called from quality-gate Step 9 when workflow files changed.
---

# GitHub Actions Code Review

This skill guides a focused, one-shot code review of GitHub Actions workflow changes. It covers workflow structure, security, efficiency, and CI/CD best practices.

## When to Use

- When `.github/workflows/**` files are in the PR diff
- When reviewing new workflows or modifying existing ones
- When action configurations in `.github/` change

**Never use this skill for:** Application code, infrastructure configs, or non-CI/CD files.

## Review Checklist

### Workflow Structure

1. **Naming & Triggers**
   - Use descriptive workflow names
   - Define triggers explicitly (`on:` section)
   - Use path filters to avoid unnecessary runs
   - Don't run on every push unless necessary
   ```yaml
   # GOOD
   name: Platform CI
   on:
     pull_request:
       paths:
         - 'apps/platform/**'
         - '.github/workflows/platform-ci.yml'
   ```

2. **Job Organization**
   - Use `needs` for job dependencies
   - Parallelize independent jobs
   - Use conditional jobs with `if:`
   - Name jobs descriptively
   ```yaml
   jobs:
     check-changes:
       name: Check for changes
       runs-on: ubuntu-latest
       outputs:
         platform: ${{ steps.filter.outputs.platform }}
     platform-ci:
       name: Platform CI
       needs: check-changes
       if: ${{ needs.check-changes.outputs.platform == 'true' }}
   ```

3. **Step Structure**
   - Name every step descriptively
   - Keep steps focused (one concern per step)
   - Use `id` for steps that produce outputs
   - Use `continue-on-error` sparingly
   ```yaml
   steps:
     - name: Checkout code
       uses: actions/checkout@v4

     - name: Setup Elixir
       id: setup-beam
       uses: erlef/setup-beam@v1
       with:
         elixir-version: '1.17'
   ```

### Security

1. **Action Versions**
   - Pin action versions with SHA, not just tags
   - Use `@v4` only for official GitHub actions
   - Verify third-party actions before using
   - Don't use `master` or `main` branches of actions
   ```yaml
   # GOOD
   uses: actions/checkout@v4  # Official action, tag is okay
   uses: erlef/setup-beam@61e01a43a562a89baf54a9ee1ed7c6d77ba9c6d3  # SHA for third-party

   # BAD
   uses: some-user/some-action@main
   ```

2. **Secrets**
   - Use `${{ secrets.SECRET_NAME }}` for sensitive data
   - Never log secrets or echo them
   - Use GitHub Environments for production secrets
   - Rotate secrets regularly
   - Don't pass secrets as command-line arguments
   ```yaml
   # GOOD
   - name: Deploy
     env:
       API_KEY: ${{ secrets.API_KEY }}
     run: deploy.sh

   # BAD
   - name: Deploy
     run: deploy.sh --api-key ${{ secrets.API_KEY }}
   ```

3. **Permissions**
   - Use minimal permissions (`permissions` block)
   - Don't use `permissions: write-all`
   - Scope permissions to job level when possible
   - Use `contents: read` for checkout-only jobs
   ```yaml
   permissions:
     contents: read
     pull-requests: write
     checks: write
   ```

4. **Code Injection**
   - Don't use `${{ github.event.head_commit.message }}` in scripts
   - Sanitize user-controlled inputs
   - Use environment variables for user input
   - Validate inputs before use
   ```yaml
   # GOOD
   - name: Echo message
     env:
       MESSAGE: ${{ github.event.head_commit.message }}
     run: echo "$MESSAGE"

   # BAD
   - name: Echo message
     run: echo "${{ github.event.head_commit.message }}"
   ```

### Efficiency

1. **Caching**
   - Use `actions/cache` or built-in caching
   - Cache dependencies (mix deps, npm modules, etc.)
   - Use cache keys that invalidate appropriately
   - Don't cache large files unnecessarily
   ```yaml
   - name: Cache mix deps
     uses: actions/cache@v4
     with:
       path: deps
       key: ${{ runner.os }}-mix-${{ hashFiles('**/mix.lock') }}
       restore-keys: |
         ${{ runner.os }}-mix-
   ```

2. **Conditional Execution**
   - Skip jobs when files haven't changed
   - Use `paths-filter` or `changed-files` actions
   - Don't run full CI for documentation-only changes
   - Use `if:` conditions on jobs and steps

3. **Artifact Management**
   - Use `actions/upload-artifact` for build outputs
   - Set appropriate retention days
   - Don't upload sensitive artifacts
   - Use artifact names that include run ID
   ```yaml
   - name: Upload coverage
     uses: actions/upload-artifact@v4
     with:
       name: coverage-${{ github.run_id }}
       path: cover/
       retention-days: 7
   ```

4. **Runner Selection**
   - Use `ubuntu-latest` for most jobs
   - Use larger runners only when necessary
   - Use self-hosted runners for specific requirements
   - Document why specific runners are needed

### Secrets & Variables

1. **Repository Secrets**
   - Use repository secrets for repo-specific values
   - Use organization secrets for shared values
   - Use environments for deployment-specific secrets
   - Document required secrets in README

2. **Variables**
   - Use `vars` for non-sensitive configuration
   - Use `env` for workflow-level constants
   - Don't mix secrets and variables
   - Document variable purposes
   ```yaml
   env:
     MIX_ENV: test
     NODE_VERSION: 20
   ```

3. **Masking**
   - GitHub auto-masks secrets in logs
   - Register additional values with `::add-mask::`
   - Don't print environment variables that might contain secrets
   - Review logs for accidental secret exposure

### Reusable Workflows

1. **Workflow Call**
   - Use `workflow_call` for reusable workflows
   - Define inputs and secrets explicitly
   - Document reusable workflow contracts
   - Version reusable workflows
   ```yaml
   on:
     workflow_call:
       inputs:
         environment:
           required: true
           type: string
       secrets:
         api_key:
           required: true
   ```

2. **Composite Actions**
   - Use composite actions for repeated steps
   - Define inputs and outputs
   - Document action usage
   - Store in `.github/actions/<name>/action.yml`

### Notifications & Status

1. **Status Checks**
   - Set up branch protection with required checks
   - Name checks clearly for PR status display
   - Use `ci.yml` as a required check aggregator
   - Don't skip required checks

2. **Notifications**
   - Use Slack/Discord integrations for failures
   - Don't notify on every successful run
   - Include useful context in notifications
   - Use `if: failure()` for failure-only notifications

3. **PR Integration**
   - Comment coverage reports on PRs
   - Use `continue-on-error` for non-blocking checks
   - Set check conclusions appropriately
   - Use `pull_request` trigger for PR checks

### Best Practices

1. **Workflow Files**
   - Use `.yml` extension consistently
   - Validate YAML syntax before committing
   - Use `yamllint` for formatting
   - Keep files under 200 lines

2. **Documentation**
   - Document workflow purpose in comments
   - Document required secrets and variables
   - Document job dependencies
   - Provide usage examples

3. **Testing**
   - Test workflows in a fork or test repo
   - Use `act` for local testing
   - Validate with `actionlint`
   - Test both success and failure paths
   ```bash
   act pull_request
   actionlint .github/workflows/*.yml
   ```

4. **Maintenance**
   - Update action versions regularly
   - Review third-party actions for updates
   - Remove unused workflows
   - Archive obsolete workflows

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: .github/workflows/ci.yml
LINE: 25
ISSUE: Using unpinned third-party action (security risk)
SEVERITY: critical
FIX:
  # Before
  - name: Setup Elixir
    uses: erlef/setup-beam@v1

  # After
  - name: Setup Elixir
    uses: erlef/setup-beam@61e01a43a562a89baf54a9ee1ed7c6d77ba9c6d3  # v1.17.0
```

Severity levels:
- **critical**: Unpinned third-party actions, exposed secrets, overly broad permissions
- **high**: Missing caching, no path filters, code injection vulnerability
- **medium**: Missing step names, suboptimal job ordering, missing artifacts
- **low**: Style inconsistency, missing comments, formatting issues

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `.github/workflows/**` files change:

```
Task: Review the following GitHub Actions diff using the review-github-actions skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this workflow
```
