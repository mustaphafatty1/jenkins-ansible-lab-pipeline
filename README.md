# Jenkins + Ansible lab pipeline

A local CI/CD lab for IT support, implementation, and DevOps-adjacent interviews. Jenkins builds and tests a small Java service, then Ansible configures two Linux hosts and deploys that service. A smoke test calls `/health` on both hosts.

Everything runs on a laptop with Docker. There is nothing to pay for and no real secrets. The sign-in, the SSH user, and the deploy key are demo values created on your machine.

**Resume bullet:** Built a local Jenkins and Ansible lab that builds and tests a Java service, configures Linux hosts, deploys the artifact, and smoke-tests it.

## Architecture

```mermaid
flowchart LR
  dev["Laptop"] --> compose["Docker Compose"]
  compose --> jenkins["Jenkins controller"]
  compose --> app01["app-01"]
  compose --> app02["app-02"]
  jenkins --> maven["Maven verify"]
  maven --> ansible["Ansible site.yml"]
  ansible --> app01
  ansible --> app02
  app01 --> health["GET /health"]
  app02 --> health
```

`app-01` and `app-02` are Ubuntu containers running `sshd`. They stand in for Linux servers. The Jenkins controller is on the same Compose network, so the pipeline talks to them by service name.

```mermaid
sequenceDiagram
  participant You
  participant Jenkins
  participant Maven
  participant Ansible
  participant Hosts as app-01 and app-02
  You->>Jenkins: Build Now
  Jenkins->>Maven: mvn verify
  Maven-->>Jenkins: tests plus status-api.jar
  Jenkins->>Ansible: site.yml using credential lab-deploy-ssh
  Ansible->>Hosts: packages, accounts, SSH, service, firewall
  Jenkins->>Ansible: smoke.yml
  Ansible->>Hosts: GET /health
  You->>Hosts: curl localhost:18081/health
```

## What it does

1. Maven compiles `status-api`, runs the unit tests, and writes `target/status-api.jar`.
2. The service answers `GET /health` and `GET /api/status`. It uses the JDK HTTP server only, so the runtime image does not need a framework.
3. Ansible, as the `deploy` user with sudo, brings each host to a known state:
   - packages, including a Java 21 runtime
   - a locked `ops` account and a `statusapi` service account
   - SSH hardening: no passwords, no root login, only `deploy`
   - the jar, a systemd unit, and a small supervisor for containers that do not run systemd
   - an iptables ruleset that allows SSH, the app port, and return traffic, and drops the rest
4. A second playbook waits for `/health` and prints the body.
5. Run the playbook again and the recap shows `changed=0`. That is the idempotence check.

## Tools

| Piece | Role |
| --- | --- |
| Java 21 | The sample service |
| Maven | Build and unit tests |
| JUnit 5 | Tests for the JSON and the HTTP routes |
| Jenkins LTS | Controller, Configuration as Code, declarative `Jenkinsfile` |
| Ansible | Inventory, three roles, site and smoke playbooks |
| ansible-lint and yamllint | Static checks |
| Docker Compose | Jenkins plus two SSH targets |
| GitHub Actions | The same Java tests, the linters, and a container lab |

Windows hosts are not part of the run. See [Optional Windows targets](#optional-windows-targets).

## Prerequisites

- Docker Engine with Compose v2, or Docker Desktop
- About 4 GB of memory for Docker
- Git
- For the host-side lab script only: a JDK 21 and Python 3.11 or newer. The Jenkins path does not need either one on the host. The script creates a local virtualenv and installs Ansible if `ansible-playbook` is not already on your `PATH`.

On Windows, use WSL2 with Docker Desktop's WSL integration. Clone the repo inside the Linux home directory, for example `~/src`, not under `/mnt/c`. Shell scripts are stored with LF line endings.

## Demo credentials

These are lab values. Do not reuse them anywhere else, and do not publish this Jenkins port.

| What | Value |
| --- | --- |
| Jenkins UI | http://127.0.0.1:8080 |
| Jenkins user | `admin` / `admin` |
| SSH user | `deploy` |
| SSH key | `keys/lab_ed25519`, created by `./scripts/bootstrap-keys.sh` |
| Jenkins credential id | `lab-deploy-ssh` |
| App on your laptop | http://127.0.0.1:18081 and http://127.0.0.1:18082 |
| App inside the Compose network | http://app-01:8080 and http://app-02:8080 |

The private key is gitignored. `scripts/bootstrap-keys.sh` creates it. The target entrypoint installs the matching public key for `deploy`.

## Repository layout

```text
Jenkinsfile                 Declarative pipeline
docker-compose.yml          Jenkins and the two targets
docker/jenkins/             Controller image, plugins, JCasC, job seed
docker/host/                Ubuntu SSH image
src/                        status-api
ansible/inventory/          docker.yml for Jenkins, ci.yml for the laptop
ansible/playbooks/          site.yml and smoke.yml
ansible/roles/baseline/     packages, accounts, SSH
ansible/roles/status_api/   jar, unit file, process supervisor
ansible/roles/firewall/     iptables ruleset
scripts/ci-lab.sh           What GitHub Actions runs
.github/workflows/ci.yml    Java, lint, and the container lab
```

## Run it

From a fresh clone:

```bash
git clone https://github.com/mustaphafatty1/jenkins-ansible-lab-pipeline.git
cd jenkins-ansible-lab-pipeline
./scripts/bootstrap-keys.sh
docker compose up -d --build
```

The first build downloads the Jenkins image, plugins, and Ubuntu packages. Give it several minutes. Watch progress with:

```bash
docker compose logs -f jenkins
```

When the UI is up, open http://127.0.0.1:8080, sign in as `admin` / `admin`, open **status-api-pipeline**, and click **Build Now**.

Or trigger the same job and stream the log from the shell:

```bash
./scripts/trigger-pipeline.sh
```

The job has four stages: Prepare workspace, Build and test, Provision and deploy, Smoke test. It runs in the Groovy sandbox, so the Jenkinsfile is limited to ordinary pipeline steps. The first run also downloads Maven dependencies into the Jenkins volume, so it is slower than the second run.

Then, from the laptop:

```bash
curl -fsS http://127.0.0.1:18081/health
curl -fsS http://127.0.0.1:18082/health
curl -fsS http://127.0.0.1:18081/api/status
curl -fsS http://127.0.0.1:18082/api/status
```

Log into a host the way an operator would:

```bash
ssh -i keys/lab_ed25519 -p 2221 \
  -o StrictHostKeyChecking=no \
  deploy@127.0.0.1
```

`app-02` is the same command on port `2222`. The login banner says the host is managed by this lab. Password login and root SSH are disabled. The playbook checks the effective `sshd` settings and fails if `passwordauthentication` or `permitrootlogin` is not `no`.

Useful follow-ups:

```bash
docker compose exec app-01 tail -n 40 /var/log/status-api/status-api.log
docker compose exec app-01 sudo iptables -S
docker compose exec app-01 /usr/local/sbin/status-api-ctl status
```

Stop the lab with `docker compose down`. Add `-v` to drop the Jenkins home volume so the next start reloads Configuration as Code and the seeded job from scratch.

### Same check the CI job runs

This path does not start Jenkins. It recreates the two targets, builds the jar, applies the playbook, checks `/health`, applies the playbook again, and fails if anything still reports `changed`.

```bash
./scripts/bootstrap-keys.sh
./scripts/ci-lab.sh
```

Leave the hosts running afterward:

```bash
KEEP_LAB=1 ./scripts/ci-lab.sh
```

`ci-lab.sh` recreates `app-01` and `app-02`. It does not remove the Jenkins volume.

## Expected output

A healthy service:

```text
$ curl -fsS http://127.0.0.1:18081/health
{"status":"UP","service":"status-api"}

$ curl -fsS http://127.0.0.1:18081/api/status
{"service":"status-api","version":"1.0.0","hostname":"app-01","status":"UP"}

$ curl -fsS http://127.0.0.1:18082/api/status
{"service":"status-api","version":"1.0.0","hostname":"app-02","status":"UP"}
```

The first Ansible apply changes the hosts. A later run on the same containers does not:

```text
PLAY RECAP *********************************************************************
app-01                     : ok=26   changed=15   unreachable=0    failed=0
app-02                     : ok=26   changed=15   unreachable=0    failed=0

PLAY RECAP *********************************************************************
app-01                     : ok=23   changed=0    unreachable=0    failed=0
app-02                     : ok=23   changed=0    unreachable=0    failed=0
```

The smoke playbook prints both payloads:

```text
ok: [app-01] => {
    "msg": "app-01 {\"status\":\"UP\",\"service\":\"status-api\"}"
}
ok: [app-02] => {
    "msg": "app-02 {\"status\":\"UP\",\"service\":\"status-api\"}"
}
```

Maven's own test run reports 8 tests, 0 failures. The exact `ok` and `changed` counts can move a little if you edit a task. `changed=0` on the second apply is the result that matters.

The Jenkins console ends with the same health JSON and the line `Finished: SUCCESS`.

## Result

After a green build you have:

- a tested jar
- two hosts with the same accounts, SSH policy, package set, and firewall
- `status-api` listening on port 8080 inside each host
- a Jenkins credential record named `lab-deploy-ssh` that the `Jenkinsfile` references by id

The systemd unit is installed at `/etc/systemd/system/status-api.service`. These containers run `sshd` as PID 1, so the role starts the process with `/usr/local/sbin/status-api-ctl` instead of `systemctl`. On a host where PID 1 is systemd, the same role enables the unit.

## GitHub Actions

`.github/workflows/ci.yml` runs on pull requests and on pushes to `main`:

1. **Build and test Java** — `./mvnw verify`
2. **Lint Ansible** — `yamllint`, `ansible-lint` (moderate profile), and `ansible-playbook --syntax-check`
3. **Deploy to lab containers** — `./scripts/ci-lab.sh` against two containers

That third job is the molecule-style test: real SSH, a real apply, a health check, and an idempotence check. It does not boot Jenkins. Plugin downloads are part of `docker compose build` on your laptop, not part of the required CI job.

## Troubleshooting

**Port 8080, 2221, 2222, 18081, or 18082 is already taken.** Stop the other process, or change the host ports in `docker-compose.yml` and the matching `ansible_port` values in `ansible/inventory/ci.yml`. The app inside the container stays on 8080.

**`Permission denied (publickey)`.** Run `./scripts/bootstrap-keys.sh`, then `docker compose up -d --force-recreate app-01 app-02` so the entrypoint installs the current public key. `chmod 600 keys/lab_ed25519` if SSH says the key is too open.

**Jenkins asks for the setup wizard.** The image sets `-Djenkins.install.runSetupWizard=false`. Recreate the controller with `docker compose down -v` and `docker compose up -d --build`. Signing in is `admin` / `admin`, from Configuration as Code, not from the wizard.

**The job is missing.** `docker/jenkins/init.groovy.d/create-pipeline.groovy` seeds `status-api-pipeline` from `/lab-src/Jenkinsfile` on startup. `docker compose logs jenkins` should contain `Seeded status-api-pipeline`. Restart the controller after you edit the Jenkinsfile so the seed script reloads it. Edits under `src/` and `ansible/` are picked up on the next build without a restart, because the Prepare stage copies `/lab-src`.

**`/health` is refused.** `docker compose exec app-01 tail -n 80 /var/log/status-api/status-api.log`. Then rerun the smoke playbook from the repo root:

```bash
export ANSIBLE_PRIVATE_KEY_FILE="$PWD/keys/lab_ed25519"
ansible-playbook ansible/playbooks/smoke.yml -i ansible/inventory/ci.yml
```

**The second apply is not `changed=0`.** Read the task that changed. A template or a `command` task without a stable `changed_when` is the usual cause. `./scripts/ci-lab.sh` fails the run if the second recap is not clean.

**Image build cannot download plugins.** The controller Dockerfile uses `jenkins-plugin-cli`. Retry `docker compose build jenkins` when the network is back. The playbook path does not need that image.

**`bash: warning: setlocale`.** Harmless. The container does not have your laptop's locale generated. SSH still works.

**WSL and `/mnt/c`.** File modes and `chmod 600` are unreliable on the Windows drive. Clone inside the WSL filesystem.

## Interview talking points

1. **Jenkins orchestrates. Ansible owns the servers.** The Jenkinsfile does not install packages or write user accounts. It builds an artifact and calls a playbook. That split is what you want when the same playbook later targets a VM instead of a container.
2. **The Jenkinsfile names a credential id.** `lab-deploy-ssh` is the only reference. The private key is injected at runtime by `withCredentials`. The demo value is `admin` / `admin` and a generated key. The shape is the same as a production credential store.
3. **Idempotence is the test that the playbook describes state.** The CI job fails if a second apply reports `changed`. `apt`, `user`, `copy`, and `template` are already idempotent. The service start task reports a change only when it actually starts the process. The firewall loads only when the rules file changed or the `LAB-INPUT` chain is missing.
4. **Containers are stand-ins, and the role knows it.** It reads `/proc/1/comm`. When PID 1 is systemd it enables `status-api.service`. In this lab PID 1 is `sshd`, so a small supervisor runs the jar. You can say that out loud and show the unit file anyway.
5. **A green playbook is not a green service.** `smoke.yml` calls `/health` on the host. The Jenkins stage also curls both hosts from the controller. Process up and HTTP up are different checks.
6. **Hardening in the lab is small and specific.** Dedicated service user, locked `ops` account, `visudo -cf` on the sudoers drop-in, `PasswordAuthentication no`, `PermitRootLogin no`, `AllowUsers deploy`, and a default-drop firewall that still allows SSH and port 8080. The targets need `NET_ADMIN` so iptables can load inside the container network namespace. A normal VM already has that.
7. **What you would add before production.** An artifact repository instead of copying the workspace jar, a real secrets manager, a Jenkins agent that is not the controller, an approval step before a production inventory, and image scanning. Say which of those you would do first and why.
8. **How you would debug a red smoke test.** Open the Ansible recap, then `/var/log/status-api/status-api.log` on the host that failed, then `iptables -S` if the log says the process is up but the curl from outside is not.

## Optional Windows targets

This lab does not require Windows. The roles use `apt` and OpenSSH, so do not point `site.yml` at a Windows host.

Ansible can manage Windows over WinRM with a separate inventory, `ansible_connection: winrm`, and the `ansible.windows` collection. That needs a Windows machine you are allowed to configure, plus WinRM, so it is not part of the default run or the CI job. A Windows group would be a second inventory file and a second playbook, not a flag on these roles.

## License

[MIT](LICENSE). The demo key and the Jenkins password are not production credentials.
