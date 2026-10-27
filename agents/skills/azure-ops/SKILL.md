---
name: azure-ops
description: Run Azure operations with az/azd safely (AKS, ACR, Storage, identity, Key Vault) without exposing secrets. Use for az or azd tasks.
allowed-tools: Bash(az account show:*), Bash(az account list:*), Bash(az group list:*), Bash(az resource list:*), Bash(az aks list:*), Bash(az aks show:*), Bash(az acr list:*), Bash(azd show:*), Bash(azd env list:*), Read, Grep, Glob
---

# Azure ops

## Workflow

1. Confirm account: `az account show` (subscription name/id).
2. Prefer resource-group–scoped commands; be explicit in prod.
3. AKS: get credentials only when needed; then use kubectl skill patterns.
4. Storage: prefer ADLS Gen2 / ABFS for Spark; avoid embedding account keys.
5. Key Vault: list/set references by name; never print secret values.

## Commands

```bash
az account show
az group list -o table
az aks list -o table
az acr list -o table
az storage account list -o table
az keyvault secret list --vault-name <name> -o table
```

## Safety

- Ask before `az group delete`, role assignment changes, or prod AKS node pool deletes.
- Redact subscription-sensitive output in summaries when appropriate.
