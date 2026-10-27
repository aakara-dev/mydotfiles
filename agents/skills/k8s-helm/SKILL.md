---
name: k8s-helm
description: Harden Kubernetes manifests and Helm charts — resources, probes, securityContext, secrets. Loads on Chart.yaml, values files and manifest directories.
paths: ["**/Chart.yaml", "**/values*.yaml", "**/templates/**/*.yaml", "**/k8s/**/*.yaml", "**/manifests/**/*.yaml", "**/kustomization.yaml"]
---

# Kubernetes / Helm

## Every workload
- `resources.requests` and `limits`; readiness + liveness (startup for slow boots) probes.
- `securityContext`: `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem` where possible.
- Pinned image tags (digest for prod). Labels/selectors consistent with the existing chart.
- No plaintext secrets in `values.yaml` or manifests: ExternalSecrets, Key Vault CSI driver, or sealed-secrets.

## Verify (offline first)
```bash
helm lint .
helm template rel . -f values.yaml | kubeconform -strict -summary -ignore-missing-schemas
kubectl apply --dry-run=server -f <file>    # needs a cluster; confirm context first
```
Confirm `kubectl config current-context` before anything that talks to a cluster.
