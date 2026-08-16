---
name: terraform-module
description: >-
  Write, review, and document Terraform modules and Terragrunt stacks for Azure —
  variables, outputs, pinning, state safety, and terraform-docs READMEs. Use when
  editing .tf/.tfvars/.hcl files, reviewing a plan, or scaffolding a module.
paths: ["**/*.tf", "**/*.tfvars", "**/*.hcl", "**/terragrunt.hcl"]
allowed-tools: Bash(terraform:*), Bash(tflint:*), Bash(terraform-docs:*), Bash(checkov:*), Read, Grep, Glob, Edit, Write
---

# terraform-module

## Module layout

```
modules/<name>/
├── main.tf         # resources only
├── variables.tf    # every input, typed, described, with a default where safe
├── outputs.tf      # every output described
├── versions.tf     # required_version + required_providers, pinned
└── README.md       # generated — never hand-edited below the marker
```

## Rules

- **Pin everything.** `required_version = "~> 1.9"` and provider versions with
  `~>`. An unpinned provider is a future outage.
- **Type every variable.** `type = string` is the minimum; prefer `object({...})`
  over untyped maps so errors surface at plan time.
- **Describe every variable and output.** `terraform-docs` renders these; an
  undescribed variable becomes an undocumented module.
- **No secrets in variables with defaults.** Mark them `sensitive = true` and
  source from Key Vault or a CI variable.
- **`for_each` over `count`** whenever the collection is keyed — `count` reindexes
  on removal and destroys the wrong resource.
- **Never commit** `*.tfstate`, `*.tfvars`, or `.terraform/`.

## Workflow

```bash
terraform fmt -recursive
terraform validate
tflint
checkov -d .                        # policy scan
terraform plan -out=tfplan          # ALWAYS plan to a file
terraform show -json tfplan | jq '.resource_changes[] | select(.change.actions[] | contains("delete"))'
terraform apply tfplan              # apply the reviewed plan, never a fresh one
```

The shell provides `tfup` for the plan→confirm→apply loop and `tfdebug` for a
one-off verbose run.

## Reviewing a plan

Report destructive changes first. For every `delete` or `replace`, state the
resource, why Terraform wants to replace it (which attribute forced it), and
whether the data is recoverable. A `replace` on a database, storage account, or
AKS node pool is a production incident waiting to happen — flag it loudly.

## Documentation

```bash
terraform-docs markdown table --output-file README.md --output-mode inject .
```

Requires the injection markers in README.md:

```markdown
<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
```

## Do not

- Do not run `terraform apply -auto-approve` outside CI.
- Do not run `terraform state rm`/`mv` without an explicit state backup first.
- Do not suggest `terraform destroy` as a fix for a state problem.
