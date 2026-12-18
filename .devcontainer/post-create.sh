#!/usr/bin/env bash
# Runs once when the Codespace is created.
set -euo pipefail
# your SSH key, authorized for the local partner account (Lecture 10: ssh partner@localhost)
[[ -f ~/.ssh/id_ed25519 ]] || ssh-keygen -t ed25519 -N '' -C "$(whoami)@ftec-labs" -f ~/.ssh/id_ed25519 -q
sudo install -o partner -g partner -m 600 ~/.ssh/id_ed25519.pub /home/partner/.ssh/authorized_keys
# trust this container's own SSH server as localhost. Read from its key files: sshd isn't running yet
# (postStartCommand starts it after this script), so ssh-keyscan would find nothing.
for k in /etc/ssh/ssh_host_*_key.pub; do echo "localhost,127.0.0.1,::1 $(cut -d' ' -f1,2 "$k")"; done >> ~/.ssh/known_hosts
# the partner bank's public key, for gpg --encrypt (Lab 10)
gpg --batch --quiet --import lab10/keys/partner-bank.pub.asc
mkdir -p outbound logs
echo "Ready. Start with: cat lab09/README.md"
