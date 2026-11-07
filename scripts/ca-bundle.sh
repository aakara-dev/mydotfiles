#!/usr/bin/env bash
# Build a PEM CA bundle from the macOS keychains: Apple's public roots plus
# anything MDM installed in the System keychain (Zscaler/Netskope/corporate roots).
# Tools that ship their own CA store (Python, uv, az, node, git, brew's curl)
# trust nothing from the keychain, so behind a TLS-inspecting proxy they fail
# until pointed at this file via CORP_CA_BUNDLE (machine.env).
#
#   scripts/ca-bundle.sh [output]     default: ~/.config/dotfiles/ca-bundle.pem
#
# Read-only on the keychains; safe to re-run (certs rotate, so bootstrap does).
set -euo pipefail

out="${1:-$HOME/.config/dotfiles/ca-bundle.pem}"
mkdir -p "$(dirname "$out")"
tmp="$(mktemp "${out}.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

security find-certificate -a -p \
  /System/Library/Keychains/SystemRootCertificates.keychain \
  /Library/Keychains/System.keychain >"$tmp"

n="$(grep -c 'BEGIN CERTIFICATE' "$tmp" || true)"
if ((n < 50)); then
  echo "ca-bundle: only $n certificates exported; refusing to replace $out" >&2
  exit 1
fi
chmod 644 "$tmp"
mv "$tmp" "$out"
trap - EXIT
echo "ca-bundle: $n certificates -> $out"
