---
name: review-opentofu-terraform
description: Deep code review skill for OpenTofu/Terraform infrastructure code. Checks for resource naming, variable validation, state management, security practices, and module structure. Provides specific fix suggestions.
when_to_use: Activate when reviewing changes to infra/opentofu/ or any .tf/.tfvars files. Called from quality-gate Step 9 when Terraform/OpenTofu files changed.
---

# OpenTofu / Terraform Code Review

This skill guides a focused, one-shot code review of OpenTofu/Terraform infrastructure changes. It covers resource definitions, modules, variables, state management, and security.

## When to Use

- When `infra/opentofu/**` or `**/*.tf` files are in the PR diff
- When `**/*.tfvars` files change
- When reviewing new modules, providers, or resource configurations

**Never use this skill for:** Kubernetes manifests, Ansible playbooks, or application code.

## Review Checklist

### Resource Definitions

1. **Resource Naming**
   - Use descriptive names that indicate purpose
   - Use `snake_case` for resource names
   - Don't use generic names like `this`, `main`, or `resource_1`
   ```hcl
   # GOOD
   resource "kind_cluster" "local_dev" {
     name = "fluxvale-local"
   }

   # BAD
   resource "kind_cluster" "this" {
     name = "cluster"
   }
   ```

2. **Resource Configuration**
   - Set required arguments explicitly
   - Use `for_each` or `count` for multiple similar resources
   - Don't hardcode values — use variables
   - Document complex resource configurations with comments

3. **Provider Configuration**
   - Pin provider versions in `required_providers`
   - Use `~>` version constraints for stability
   - Configure provider-specific settings in separate blocks
   ```hcl
   terraform {
     required_providers {
       kind = {
         source  = "tehcyx/kind"
         version = "~> 0.4"
       }
     }
   }
   ```

4. **Meta-Arguments**
   - Use `depends_on` only when implicit dependencies don't work
   - Use `lifecycle` blocks for create-before-destroy or prevent-destroy
   - Use `for_each` over `count` when order doesn't matter
   ```hcl
   lifecycle {
     create_before_destroy = true
     prevent_destroy       = true  # For critical resources
   }
   ```

### Variables

1. **Variable Definitions**
   - Define all inputs in `variables.tf`
   - Provide descriptions for every variable
   - Set types explicitly (`string`, `number`, `bool`, `list`, `map`, `object`)
   - Use validation blocks for input constraints
   ```hcl
   variable "cluster_name" {
     description = "Name of the Kubernetes cluster"
     type        = string
     default     = "fluxvale-local"

     validation {
       condition     = can(regex("^[a-z0-9-]+$", var.cluster_name))
       error_message = "Cluster name must be lowercase alphanumeric with hyphens only."
     }
   }
   ```

2. **Sensitive Variables**
   - Mark sensitive variables with `sensitive = true`
   - Never log sensitive values
   - Use environment variables or secret stores for sensitive inputs
   ```hcl
   variable "api_key" {
     description = "API key for external service"
     type        = string
     sensitive   = true
   }
   ```

3. **Defaults**
   - Provide sensible defaults where possible
   - Document why defaults were chosen
   - Use `null` for optional values rather than empty strings

### Outputs

1. **Output Definitions**
   - Define all outputs in `outputs.tf`
   - Provide descriptions for every output
   - Mark sensitive outputs with `sensitive = true`
   - Don't output secrets unless necessary
   ```hcl
   output "kubeconfig_path" {
     description = "Path to the generated kubeconfig file"
     value       = local_file.kubeconfig.filename
   }

   output "cluster_endpoint" {
     description = "Kubernetes API server endpoint"
     value       = kind_cluster.local_dev.endpoint
     sensitive   = true
   }
   ```

2. **Output Usage**
   - Reference outputs from other modules
   - Don't hardcode values that should come from outputs
   - Document output formats (e.g., "URL with protocol")

### Modules

1. **Module Structure**
   - Use standard layout:
     ```
     modules/<name>/
     ├── main.tf
     ├── variables.tf
     ├── outputs.tf
     ├── versions.tf
     └── README.md
     ```
   - Keep modules focused — one purpose per module
   - Don't nest modules more than 2-3 levels deep

2. **Module Calls**
   - Use `source` with relative paths for local modules
   - Pin module versions for remote modules (Git, registry)
   - Pass variables explicitly (don't rely on implicit inheritance)
   ```hcl
   module "cluster" {
     source = "../modules/kind"

     cluster_name = var.cluster_name
     node_count   = var.node_count
   }
   ```

3. **Module Documentation**
   - Document required and optional inputs
   - Document outputs and their formats
   - Provide usage examples
   - Document provider requirements

### State Management

1. **Backend Configuration**
   - Use remote state (S3, GCS, Azure Blob, Terraform Cloud)
   - Enable state locking (DynamoDB for S3, native for others)
   - Encrypt state at rest
   - Use workspaces for environment separation
   ```hcl
   terraform {
     backend "s3" {
       bucket         = "fluxvale-terraform-state"
       key            = "infrastructure/terraform.tfstate"
       region         = "us-east-1"
       encrypt        = true
       dynamodb_table = "terraform-locks"
     }
   }
   ```

2. **State Security**
   - Never commit `.tfstate` files to git
   - Add `.terraform/` and `*.tfstate*` to `.gitignore`
   - Restrict access to state files
   - Regularly backup state files

3. **State Operations**
   - Use `terraform plan` before every apply
   - Review plan output carefully
   - Use `-target` sparingly — prefer full applies
   - Don't use `terraform refresh` unless troubleshooting

### Security

1. **Credentials**
   - Never hardcode credentials in `.tf` files
   - Use environment variables: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`
   - Use IAM roles/instance profiles where possible
   - Use `~/.aws/credentials` or similar credential files
   - Rotate credentials regularly

2. **Encryption**
   - Enable encryption for all state backends
   - Use KMS for S3 buckets storing state
   - Encrypt sensitive outputs
   - Use TLS for all provider connections

3. **Network Security**
   - Don't expose management ports (22, 3389) to 0.0.0.0/0
   - Use security groups/firewall rules minimally
   - Enable VPC flow logs
   - Use private subnets for internal resources

4. **Least Privilege**
   - Use minimal IAM policies for Terraform execution
   - Don't use root/admin credentials
   - Scope permissions to specific resources
   - Use service accounts/roles per environment

### Formatting & Style

1. **HCL Formatting**
   - Run `terraform fmt` or `tofu fmt` before committing
   - Use 2 spaces for indentation
   - Align equals signs for readability
   - Keep lines under 80 characters where possible
   ```bash
   tofu fmt -recursive
   ```

2. **Comments**
   - Use `#` for single-line comments
   - Document complex logic and workarounds
   - Explain why, not what (the code shows what)
   - Comment resource dependencies

3. **File Organization**
   - Separate concerns: `main.tf`, `variables.tf`, `outputs.tf`
   - Use `locals.tf` for local values
   - Use `data.tf` for data sources
   - Keep files under 200 lines

### Validation & Testing

1. **Static Analysis**
   - Run `tofu validate` to check syntax and types
   - Use `tflint` for additional linting
   - Use `checkov` or `tfsec` for security scanning
   ```bash
   tofu validate
   tflint --recursive
   tfsec .
   ```

2. **Plan Review**
   - Always review `tofu plan` output before applying
   - Check for unexpected resource changes
   - Verify no resources will be destroyed unintentionally
   - Use `tofu plan -out=plan.tfplan` for saved plans

3. **Testing**
   - Use `terraform test` (HCL-based testing) for module validation
   - Use Terratest (Go) for integration testing
   - Test modules in isolation before using in root modules

### Providers

1. **Provider Configuration**
   - Configure providers in root module only
   - Pass provider configurations to child modules if needed
   - Use aliases for multiple instances of the same provider
   ```hcl
   provider "aws" {
     region = "us-east-1"
     alias  = "primary"
   }

   provider "aws" {
     region = "us-west-2"
     alias  = "secondary"
   }
   ```

2. **Provider Versions**
   - Pin to major versions: `~> 5.0`
   - Don't use `>=` without upper bounds
   - Test provider upgrades in isolation
   - Document breaking changes in provider updates

### Data Sources

1. **External Data**
   - Use data sources to query existing resources
   - Don't use data sources for resources managed by the same config
   - Cache data source results with `locals`
   - Document data source queries

2. **External Scripts**
   - Use `external` data source sparingly
   - Prefer native Terraform data sources
   - Document script dependencies
   - Keep external scripts in `scripts/` directory

### Workspaces

1. **Environment Separation**
   - Use workspaces for environment separation (dev, staging, prod)
   - Or use separate directories with shared modules
   - Don't mix environment-specific resources in the same workspace
   - Document workspace naming conventions

2. **Workspace Variables**
   - Use `terraform.tfvars` per workspace
   - Or use environment-specific variable files
   - Don't hardcode environment names in modules

## Fix Suggestions Format

When issues are found, provide fixes in this format:

```
FILE: infra/opentofu/modules/kind/main.tf
LINE: 5
ISSUE: Missing resource description and labels
SEVERITY: medium
FIX:
  # Before
  resource "kind_cluster" "this" {
    name = var.cluster_name
  }

  # After
  resource "kind_cluster" "local_dev" {
    name           = var.cluster_name
    wait_for_ready = true
  }
```

Severity levels:
- **critical**: Exposed credentials, unencrypted state, overly permissive security groups
- **high**: Missing variable validation, no backend configuration, deprecated providers
- **medium**: Missing descriptions, poor naming, missing outputs
- **low**: Formatting issues, missing comments, style inconsistency

## Usage from Quality Gate

This skill is invoked from quality-gate Step 9 when `**/*.tf` or `**/*.tfvars` files change:

```
Task: Review the following OpenTofu/Terraform diff using the review-opentofu-terraform skill.

<diff output>

Check all items in the Review Checklist above.
Provide fix suggestions for any issues found.
If no issues found, respond with exactly: CODE_REVIEW_APPROVED
```

## One-Line Usage

```
Review this Terraform module
```
