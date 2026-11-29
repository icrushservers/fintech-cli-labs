#!/usr/bin/env bash
# Build Lecture 11's two images (reference versions) and load them into the minikube cluster.
# Usage: ./lab12/setup-images.sh        (start the cluster first: minikube start)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
minikube status >/dev/null 2>&1 || { echo "minikube isn't running: minikube start --driver=docker --cpus=2 --memory=3g" >&2; exit 2; }
docker build -q -t fintech/rates-api:1.0 "$here/images/rates-api" >/dev/null
docker build -q -t fintech/eod:1.0 "$here/images/eod" >/dev/null
docker tag fintech/rates-api:1.0 fintech/rates-api:1.1        # a "new release" for T3 (same content)
for img in fintech/rates-api:1.0 fintech/rates-api:1.1 fintech/eod:1.0; do
  echo "loading $img into minikube"; minikube image load "$img"
done
minikube image ls | grep fintech
