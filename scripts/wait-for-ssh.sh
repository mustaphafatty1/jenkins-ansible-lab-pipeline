#!/usr/bin/env bash
# Block until both lab targets accept SSH with the demo key.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
key="${ANSIBLE_PRIVATE_KEY_FILE:-${root}/keys/lab_ed25519}"
chmod 600 "$key"

for port in 2221 2222; do
  ready=0
  for _ in $(seq 1 30); do
    if ssh -i "$key" \
      -p "$port" \
      -o BatchMode=yes \
      -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null \
      -o ConnectTimeout=2 \
      deploy@127.0.0.1 true; then
      ready=1
      break
    fi
    sleep 2
  done
  if [[ "$ready" != 1 ]]; then
    echo "Timed out waiting for SSH on 127.0.0.1:${port}" >&2
    exit 1
  fi
  echo "SSH is up on port ${port}"
done
