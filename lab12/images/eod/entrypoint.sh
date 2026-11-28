#!/usr/bin/env bash
# Container entrypoint for the EOD job: prepare a private GnuPG home, import the partner's PUBLIC key
# (mounted at run time, never baked into the image), then hand over to eod_recon.sh.
# exec replaces this shell, so eod_recon.sh's exit code becomes the container's exit code.
set -euo pipefail
export GNUPGHOME=${GNUPGHOME:-/tmp/gnupg}
mkdir -p "$GNUPGHOME" && chmod 700 "$GNUPGHOME"
key=${PARTNER_KEY:-/keys/partner-bank.pub.asc}
gpg --batch --quiet --import "$key" 2>/dev/null || { echo "entrypoint: cannot import partner key from $key" >&2; exit 2; }
exec /app/eod_recon.sh "$@"
