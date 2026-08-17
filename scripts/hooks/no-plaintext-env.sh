#!/usr/bin/env bash
# Reject any staged .env file. Secrets never live in this repo — see
# ~/.zshrc.local (machine-local, gitignored, never committed).
#
# Passing this hook requires the filename to end in .env.example / .env.template.
set -euo pipefail

fail=0

for file in "$@"; do
  case "$file" in
    *.env.example | *.env.template)
      continue
      ;;
    *.env)
      echo "ERROR: $file is a plaintext .env file and must not be committed." >&2
      echo "       Export credentials in ~/.zshrc.local instead — it is machine-local" >&2
      echo "       and never committed." >&2
      fail=1
      ;;
  esac
done

exit "$fail"
