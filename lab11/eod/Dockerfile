# T3: package Lecture 10's EOD job.   Build:  docker build -t fintech/eod:1.0 lab11/eod
# eod_recon.sh is the Lecture 10 solution plus an optional RATES_URL step; entrypoint.sh imports the
# partner's public key (mounted at /keys at run time) and then runs eod_recon.sh. Check: ./lab11/check.sh t3

FROM debian:bookworm-slim

# TODO 1: one RUN that installs gawk gnupg jq curl ca-certificates with apt-get
#         (update, install -y --no-install-recommends, then delete /var/lib/apt/lists/*)

# TODO 2: create a system user with UID 10001 and no home directory

WORKDIR /app
# TODO 3: COPY eod_recon.sh and entrypoint.sh into /app/ and make them executable (0755)

# TODO 4: set DROP_ROOT=/data/drop OUT_ROOT=/data/outbound LOG_DIR=/data/logs TZ=America/Chicago

USER 10001
# TODO 5: ENTRYPOINT runs /app/entrypoint.sh (exec form), so `docker run IMAGE 2026-12-01` passes the date
