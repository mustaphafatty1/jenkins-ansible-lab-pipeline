// Declarative pipeline for the local lab.
// When /lab-src is mounted (docker compose), that tree is the workspace.
// A controller configured with real SCM can use the same file via checkout scm.

pipeline {
    agent any

    options {
        timestamps()
        ansiColor('xterm')
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        ANSIBLE_CONFIG = "${WORKSPACE}/ansible.cfg"
        ANSIBLE_HOST_KEY_CHECKING = 'False'
        ANSIBLE_NOCOLOR = '1'
    }

    stages {
        stage('Prepare workspace') {
            steps {
                sh '''#!/bin/bash
                    set -euo pipefail
                    if [ -f /lab-src/pom.xml ]; then
                        tar -C /lab-src -cf - --exclude .git --exclude target . | tar -xf -
                    fi
                '''
                script {
                    if (!fileExists('pom.xml')) {
                        checkout scm
                    }
                }
                sh 'test -f pom.xml && test -f ansible/playbooks/site.yml'
            }
        }

        stage('Build and test') {
            steps {
                sh 'mvn -B -ntp verify'
            }
            post {
                always {
                    junit testResults: 'target/surefire-reports/*.xml', allowEmptyResults: true
                }
            }
        }

        stage('Provision and deploy') {
            steps {
                withCredentials([sshUserPrivateKey(
                    credentialsId: 'lab-deploy-ssh',
                    keyFileVariable: 'ANSIBLE_PRIVATE_KEY_FILE',
                    usernameVariable: 'DEPLOY_USER'
                )]) {
                    sh '''#!/bin/bash
                        set -euo pipefail
                        chmod 600 "$ANSIBLE_PRIVATE_KEY_FILE"
                        ansible-playbook ansible/playbooks/site.yml -i ansible/inventory/docker.yml
                    '''
                }
            }
        }

        stage('Smoke test') {
            steps {
                withCredentials([sshUserPrivateKey(
                    credentialsId: 'lab-deploy-ssh',
                    keyFileVariable: 'ANSIBLE_PRIVATE_KEY_FILE',
                    usernameVariable: 'DEPLOY_USER'
                )]) {
                    sh '''#!/bin/bash
                        set -euo pipefail
                        chmod 600 "$ANSIBLE_PRIVATE_KEY_FILE"
                        ansible-playbook ansible/playbooks/smoke.yml -i ansible/inventory/docker.yml
                        echo "--- health checks from the Jenkins controller ---"
                        curl -fsS http://app-01:8080/health
                        echo
                        curl -fsS http://app-02:8080/health
                        echo
                        curl -fsS http://app-01:8080/api/status
                        echo
                        curl -fsS http://app-02:8080/api/status
                        echo
                    '''
                }
            }
        }
    }

    post {
        success {
            echo 'status-api is deployed. From the laptop: curl -fsS http://127.0.0.1:18081/health'
        }
        failure {
            echo 'Pipeline failed. Read /var/log/status-api/status-api.log on a target, or: docker compose logs jenkins'
        }
    }
}
