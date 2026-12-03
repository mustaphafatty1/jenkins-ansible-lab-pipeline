#!/bin/bash
# Prepare demo credentials and Configuration as Code, then start Jenkins.
set -euo pipefail

mkdir -p /var/jenkins_home/lab-keys /var/jenkins_home/casc /var/jenkins_home/init.groovy.d

if [[ -f /run/secrets/lab_ed25519 ]]; then
  cp /run/secrets/lab_ed25519 /var/jenkins_home/lab-keys/lab_ed25519
  chmod 600 /var/jenkins_home/lab-keys/lab_ed25519
else
  echo "Missing /run/secrets/lab_ed25519. Run ./scripts/bootstrap-keys.sh first." >&2
  exit 1
fi

if [[ -f /lab-src/docker/jenkins/casc/jenkins.yaml ]]; then
  lab_src=/lab-src/docker/jenkins
else
  lab_src=/usr/local/share/lab-jenkins
fi

cp "${lab_src}/casc/jenkins.yaml" /var/jenkins_home/casc/jenkins.yaml
cp "${lab_src}/init.groovy.d/"*.groovy /var/jenkins_home/init.groovy.d/
chown -R 1000:1000 \
  /var/jenkins_home/lab-keys \
  /var/jenkins_home/casc \
  /var/jenkins_home/init.groovy.d

exec /usr/local/bin/jenkins.sh "$@"
