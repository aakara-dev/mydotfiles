---
name: docker-image
description: >-
  Build optimized multi-stage Dockerfiles and Compose setups, including uv-based
  Python images for Data Eng workloads. Use when writing Dockerfiles, compose
  files, or containerizing Python/Spark/API services.
paths: ["**/Dockerfile*", "**/compose*.yml", "**/compose*.yaml", "**/docker-compose*.yml", "**/docker-compose*.yaml"]
---

# Docker image

## Workflow

1. Choose base images (pin tags); multi-stage: build → runtime.
2. Python: install with `uv` in builder; copy venv/wheels to slim runtime.
3. Run as non-root; set `WORKDIR`; use healthchecks in Compose when useful.
4. Never bake secrets; use BuildKit secret mounts or runtime env.
5. Add standard Dockerfile `#` header on new files.

## Skeleton ideas

- Builder: install deps with `uv sync --frozen`
- Runtime: copy `.venv` or app only; `USER` non-root
- Compose: named volumes for local data; bind-mount code only in dev

## Checklist

- [ ] Pinned bases
- [ ] Non-root user
- [ ] `.dockerignore` excludes secrets/data/venvs
- [ ] No secret layers
