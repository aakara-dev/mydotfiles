---
name: aks-debug
description: Debug failing workloads on AKS or Rancher Desktop with kubectl/helm — crashloops, pending pods, probes, image pulls, networking.
allowed-tools: Bash(kubectl get:*), Bash(kubectl describe:*), Bash(kubectl logs:*), Bash(kubectl top:*), Bash(kubectl events:*), Bash(kubectl config current-context:*), Bash(helm list:*), Bash(helm status:*), Bash(helm history:*), Bash(stern:*), Read, Grep, Glob
---

# AKS / K8s debug

## Workflow

1. Confirm context: `kubectl config current-context` (and cluster name).
2. Gather: `get` → `describe` → `logs` → `events` (newest first).
3. Check probes, resources, image pull, mounts, and network policies.
4. For Helm: `helm list -A`, `helm status`, `helm get values`.
5. Propose the smallest fix; ask before deletes or production restarts.

## Commands

```bash
kubectl config get-contexts
kubectl get pods -A
kubectl describe pod -n <ns> <pod>
kubectl logs -n <ns> <pod> --tail=200
kubectl get events -n <ns> --sort-by='.lastTimestamp'
helm list -A
```

## Safety

- Never dump full kubeconfig or secrets from mounts.
- Ask before `kubectl delete`, scale-to-zero on prod, or node drains.
