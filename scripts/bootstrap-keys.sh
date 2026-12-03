#!/usr/bin/env bash
# Create the lab-only SSH key if it is not already on disk.
# The private key is gitignored. It is a demo credential, not a production secret.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "${root}/keys"

if [[ ! -f "${root}/keys/lab_ed25519" ]]; then
  ssh-keygen -t ed25519 \
    -f "${root}/keys/lab_ed25519" \
    -N "" \
    -C "lab-only-demo-key-not-for-production"
fi

chmod 600 "${root}/keys/lab_ed25519"
chmod 644 "${root}/keys/lab_ed25519.pub"
echo "Lab key ready: ${root}/keys/lab_ed25519"
