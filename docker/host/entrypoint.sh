#!/bin/bash
# Install the lab public key, then run sshd as PID 1.
set -euo pipefail

pub=/run/secrets/lab_ed25519.pub
if [[ ! -f "$pub" ]]; then
  echo "Missing ${pub}. Run ./scripts/bootstrap-keys.sh before docker compose up." >&2
  exit 1
fi

install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
install -m 600 -o deploy -g deploy "$pub" /home/deploy/.ssh/authorized_keys

exec /usr/sbin/sshd -D -e
