#!/usr/bin/env bash
# Reject any staged .env file that is not sops-encrypted.
#
# Passing this hook requires either:
#   * the filename ends in .enc.env AND the content carries a sops block, or
#   * the filename ends in .env.example / .env.template
set -euo pipefail

fail=0

for file in "$@"; do
  case "$file" in
    *.env.example | *.env.template | *.enc.env.example)
      continue
      ;;
    *.enc.env)
      if ! grep -q 'sops' "$file" 2>/dev/null; then
        echo "ERROR: $file is named .enc.env but contains no sops metadata." >&2
        echo "       Encrypt it:  sops encrypt -i '$file'" >&2
        fail=1
      fi
      ;;
    *.env)
      echo "ERROR: $file is a plaintext .env file and must not be committed." >&2
      echo "       Move its contents into a sops-encrypted *.enc.env instead:" >&2
      echo "         scripts/secrets.sh edit shared|personal|work" >&2
      fail=1
      ;;
  esac
done

exit "$fail"
