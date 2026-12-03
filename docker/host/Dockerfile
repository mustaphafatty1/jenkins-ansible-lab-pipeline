FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

# Minimal SSH target. Ansible installs the JDK, the service account, and the app.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        openssh-server \
        python3 \
        python3-apt \
        sudo \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/run/sshd \
    && ssh-keygen -A \
    && useradd -m -s /bin/bash deploy \
    && install -d -m 700 -o deploy -g deploy /home/deploy/.ssh \
    && printf 'deploy ALL=(ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/deploy \
    && chmod 440 /etc/sudoers.d/deploy

COPY entrypoint.sh /usr/local/bin/lab-entrypoint.sh
RUN chmod 755 /usr/local/bin/lab-entrypoint.sh

EXPOSE 22

ENTRYPOINT ["/usr/local/bin/lab-entrypoint.sh"]
