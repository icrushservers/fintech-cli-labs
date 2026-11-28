# EOD job: Lecture 10's script in a container. Build: docker build -t fintech/eod:1.0 lab11/eod
FROM debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends gawk gnupg jq curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN useradd --system --uid 10001 --no-create-home eod

WORKDIR /app
COPY eod_recon.sh entrypoint.sh /app/
RUN chmod 0755 /app/eod_recon.sh /app/entrypoint.sh

ENV DROP_ROOT=/data/drop OUT_ROOT=/data/outbound LOG_DIR=/data/logs TZ=America/Chicago
USER 10001
ENTRYPOINT ["/app/entrypoint.sh"]
