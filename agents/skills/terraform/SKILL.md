---
name: terraform
description: Terraform for Azure — module layout, pinning, state safety, plan review, terraform-docs. Loads when editing .tf files.
paths: ["**/*.tf", "**/.terraform-version", "**/*.tfvars.example"]
allowed-tools: Bash(terraform fmt:*), Bash(terraform validate:*), Bash(terraform plan:*), Bash(terraform show:*), Bash(terraform-docs:*), Bash(trivy config:*), Read, Grep, Glob, Edit, Write
---

# Terraform

## Module layout
`main.tf` (resources) · `variables.tf` (typed + described) · `outputs.tf` (described) ·
`versions.tf` (`required_version` + `required_providers`, pinned with `~>`) · `README.md` (generated).
`tenv` installs the version the pin asks for — check `terraform version` matches before planning.

## Rules
- Prefer `object({...})` types over untyped maps; `for_each` over `count` for keyed collections.
- Credential inputs: `sensitive = true`, no default, sourced from Key Vault or CI variables.
- Never commit `*.tfstate`, `*.tfvars`, `.terraform/`. Never `-auto-approve` outside CI.
- Look up azurerm/azuread resource arguments in the provider docs for the **pinned** version; don't guess.

## Workflow
```bash
terraform fmt -recursive && terraform validate
trivy config .                                # IaC misconfiguration scan
terraform plan -out=tfplan
terraform show -json tfplan | jq -r '.resource_changes[] | select(.change.actions | index("delete")) | .address'
terraform apply tfplan                        # only the reviewed plan — ask first
terraform-docs markdown table --output-file README.md --output-mode inject .
```

## Reviewing a plan
Report `delete`/`replace` first: resource, the attribute forcing replacement, whether data is recoverable.
A replace on a database, storage account, Key Vault or AKS node pool is a likely incident — flag it loudly.
Don't run `state rm`/`mv` without a state backup; don't suggest `destroy` to fix state drift.
