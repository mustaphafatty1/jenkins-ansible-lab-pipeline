#!/usr/bin/env bash
# Wait for the local Jenkins, start status-api-pipeline, and print the console log.
set -euo pipefail

jenkins_url="${JENKINS_URL:-http://127.0.0.1:8080}"
jenkins_user="${JENKINS_USER:-admin}"
jenkins_password="${JENKINS_PASSWORD:-admin}"
job="status-api-pipeline"

echo "Waiting for Jenkins at ${jenkins_url}"
ready=0
for _ in $(seq 1 60); do
  if curl -fsS -o /dev/null -u "${jenkins_user}:${jenkins_password}" "${jenkins_url}/login"; then
    ready=1
    break
  fi
  sleep 5
done
if [[ "$ready" != 1 ]]; then
  echo "Jenkins did not become ready. Try: docker compose logs jenkins" >&2
  exit 1
fi

echo "Waiting for job ${job}"
ready=0
for _ in $(seq 1 40); do
  if curl -fsS -o /dev/null -u "${jenkins_user}:${jenkins_password}" "${jenkins_url}/job/${job}/api/json"; then
    ready=1
    break
  fi
  sleep 3
done
if [[ "$ready" != 1 ]]; then
  echo "Job ${job} was not created. Try: docker compose logs jenkins" >&2
  exit 1
fi

next="$(curl -fsS -u "${jenkins_user}:${jenkins_password}" "${jenkins_url}/job/${job}/api/json" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["nextBuildNumber"])')"

cookie="$(mktemp)"
crumb_json="$(curl -fsS -u "${jenkins_user}:${jenkins_password}" -c "$cookie" "${jenkins_url}/crumbIssuer/api/json" || true)"
if [[ -n "$crumb_json" ]]; then
  field="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["crumbRequestField"])' "$crumb_json")"
  crumb="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["crumb"])' "$crumb_json")"
  curl -fsS -u "${jenkins_user}:${jenkins_password}" -b "$cookie" -H "${field}: ${crumb}" \
    -X POST "${jenkins_url}/job/${job}/build" >/dev/null
else
  curl -fsS -u "${jenkins_user}:${jenkins_password}" -X POST "${jenkins_url}/job/${job}/build" >/dev/null
fi

echo "Triggered ${job} #${next}"
for _ in $(seq 1 120); do
  body="$(curl -fsS -u "${jenkins_user}:${jenkins_password}" "${jenkins_url}/job/${job}/${next}/api/json" 2>/dev/null || true)"
  if [[ -n "$body" ]] && python3 -c 'import json,sys; d=json.loads(sys.argv[1]); sys.exit(0 if d.get("result") else 1)' "$body"; then
    result="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["result"])' "$body")"
    echo "Build #${next}: ${result}"
    curl -fsS -u "${jenkins_user}:${jenkins_password}" "${jenkins_url}/job/${job}/${next}/consoleText" || true
    [[ "$result" == "SUCCESS" ]]
    exit $?
  fi
  sleep 5
done

echo "Timed out waiting for build #${next}" >&2
exit 1
