---
name: yaml-helm
description: >-
  Harden Kubernetes manifests and Helm charts (resources, probes, values,
  secrets handling) for AKS and Rancher Desktop. Use when editing Helm charts,
  values.yaml, or K8s YAML manifests.
paths: ["**/*.yml", "**/*.yaml", "**/Chart.yaml", "**/values*.yaml"]
---

# YAML / Helm

## Workflow

1. Detect Helm chart vs raw manifests.
2. Ensure `resources`, readiness/liveness probes, and securityContext where appropriate.
3. Keep secrets out of `values.yaml`; use sealed-secrets / ExternalSecrets / CI vars.
4. Align labels/selectors with existing release conventions.
5. Validate with `helm template` / `helm lint` when chart present.

## Commands

```bash
helm lint .
helm template release . -f values.yaml
kubectl apply --dry-run=client -f <file>
```

## Checklist

- [ ] Requests/limits set
- [ ] Probes configured
- [ ] No plaintext secrets
- [ ] Image tags pinned
- [ ] Non-root, no `privileged` unless required; labels match existing charts
