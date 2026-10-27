---
name: azure-ops
description: >-
  Perform Azure operations safely with az CLI for AKS, ACR, storage, identity,
  and Key Vault (without dumping secrets). Use when the user works with Azure,
  AKS, storage accounts, Key Vault, or az commands.
allowed-tools: Bash(az:*), Read, Grep, Glob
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
- Pass `--subscription` explicitly when more than one is in play; confirm the
  kubectl context before mutating AKS.
- Spark storage paths use `abfss://`; prefer managed identities over account keys.
