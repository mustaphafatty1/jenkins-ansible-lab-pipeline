#!/usr/bin/env bash
# Build the jar, configure the lab containers, prove a second run changes nothing,
# and hit /health on both hosts. GitHub Actions runs this same script.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker is required." >&2
  exit 1
fi
if ! command -v java >/dev/null 2>&1; then
  echo "JDK 21 or newer is required on the host for this script. The Jenkins path does not need a host JDK." >&2
  exit 1
fi

./scripts/bootstrap-keys.sh

if ! command -v ansible-playbook >/dev/null 2>&1; then
  python3 -m venv .venv
  .venv/bin/pip install -r requirements-dev.txt
  export PATH="${root}/.venv/bin:${PATH}"
fi

export ANSIBLE_PRIVATE_KEY_FILE="${ANSIBLE_PRIVATE_KEY_FILE:-${root}/keys/lab_ed25519}"
export ANSIBLE_CONFIG="${root}/ansible.cfg"
export ANSIBLE_HOST_KEY_CHECKING=False
export ANSIBLE_NOCOLOR=1

cleanup() {
  status=$?
  if [[ "${KEEP_LAB:-0}" != "1" ]]; then
    docker compose rm -sf app-01 app-02 >/dev/null 2>&1 || true
  fi
  exit "$status"
}
trap cleanup EXIT

docker compose up -d --build --force-recreate --wait app-01 app-02
./scripts/wait-for-ssh.sh
./mvnw -B -ntp verify

first="$(mktemp)"
second="$(mktemp)"

echo "===== first apply ====="
ansible-playbook ansible/playbooks/site.yml -i ansible/inventory/ci.yml | tee "$first"
python3 - "$first" <<'PY'
import pathlib, sys
text = pathlib.Path(sys.argv[1]).read_text()
if "PLAY RECAP" not in text:
    sys.exit("ansible did not print a PLAY RECAP")
changed = 0
for line in text.split("PLAY RECAP", 1)[1].splitlines():
    if "changed=" not in line:
        continue
    changed += int(line.split("changed=")[1].split()[0])
if changed < 1:
    sys.exit("expected the first apply to change the hosts")
print(f"first apply changed={changed}")
PY

echo "===== health from the host ====="
curl -fsS http://127.0.0.1:18081/health
echo
curl -fsS http://127.0.0.1:18082/health
echo
curl -fsS http://127.0.0.1:18081/api/status
echo
curl -fsS http://127.0.0.1:18082/api/status
echo

echo "===== second apply (idempotence) ====="
ansible-playbook ansible/playbooks/site.yml -i ansible/inventory/ci.yml | tee "$second"
python3 - "$second" <<'PY'
import pathlib, sys
text = pathlib.Path(sys.argv[1]).read_text()
if "PLAY RECAP" not in text:
    sys.exit("ansible did not print a PLAY RECAP")
bad = []
for line in text.split("PLAY RECAP", 1)[1].splitlines():
    if "changed=" not in line:
        continue
    count = int(line.split("changed=")[1].split()[0])
    if count != 0:
        bad.append(line.strip())
if bad:
    sys.exit("idempotence failed:\n" + "\n".join(bad))
print("second apply changed=0")
PY

echo "===== smoke playbook ====="
ansible-playbook ansible/playbooks/smoke.yml -i ansible/inventory/ci.yml
echo "Lab test passed."
