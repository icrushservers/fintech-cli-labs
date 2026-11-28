# Ubuntu 24.04 with GNU tools, so every student runs the same commands (macOS ships BSD versions).
FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

ENV TZ=America/Chicago DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      gawk jq gnupg tmux cron shellcheck rsync openssh-client openssh-server \
      htop tree bc file less nano vim curl unzip zip tzdata man-db python3 \
 && ln -fs /usr/share/zoneinfo/$TZ /etc/localtime && dpkg-reconfigure -f noninteractive tzdata \
 && rm -rf /var/lib/apt/lists/*

# Databricks CLI (Lecture 10, section 7)
RUN curl -fsSL https://raw.githubusercontent.com/databricks/setup-cli/main/install.sh | sh

# A local "partner bank" SFTP account for the Lecture 10 transfer demo (key login only)
RUN useradd -m -s /bin/bash partner && mkdir -p /home/partner/inbound /home/partner/.ssh \
 && chown -R partner:partner /home/partner && chmod 700 /home/partner/.ssh \
 && sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config
