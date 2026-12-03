FROM jenkins/jenkins:lts-jdk21

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ansible \
        ca-certificates \
        curl \
        git \
        maven \
        openssh-client \
        python3 \
    && rm -rf /var/lib/apt/lists/*

COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

COPY casc /usr/local/share/lab-jenkins/casc
COPY init.groovy.d /usr/local/share/lab-jenkins/init.groovy.d
COPY entrypoint.sh /usr/local/bin/lab-entrypoint.sh
RUN chmod 755 /usr/local/bin/lab-entrypoint.sh

# The entrypoint copies the demo key into place as root, then jenkins.sh
# drops privileges to the jenkins user.
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/lab-entrypoint.sh"]
