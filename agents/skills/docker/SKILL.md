---
name: docker
description: Multi-stage Dockerfiles and Compose, uv-based Python images, non-root, no secret layers. Loads on Dockerfile and compose files.
paths: ["**/Dockerfile*", "**/compose*.yml", "**/compose*.yaml", "**/docker-compose*.yml", "**/docker-compose*.yaml"]
---

# Docker

- Multi-stage: builder installs with `uv sync --frozen --no-dev`; runtime copies only the venv/app.
- Pin base tags (digest for prod); non-root `USER`; explicit `WORKDIR`; `HEALTHCHECK` or Compose healthcheck.
- No secrets in layers: `RUN --mount=type=secret,id=...` or runtime env. `.dockerignore` excludes `.env`, `.venv`, data, `.git`.
- Same CLI on both runtimes: Docker Desktop or Rancher Desktop (moby engine) — use `docker`/`docker compose`.
- Verify: `hadolint Dockerfile`, `docker build .`, `trivy image <tag>`, `dive <tag>` for size.
