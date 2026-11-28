#!/usr/bin/env bash
# Put a fresh copy of the 1 and 2 December drops into the cluster as ConfigMaps, and the partner bank's
# public key in as a Secret. Safe to rerun (it replaces them).
# Usage: ./lab12/make-drop-configmaps.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd)
ns=fintech
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
python3 "$root/tools/data_gen.py" "$tmp" >/dev/null           # pristine data, whatever Lecture 10 did to yours
for day in 2026-12-01 2026-12-02; do
  kubectl -n "$ns" delete configmap "drop-$day" --ignore-not-found >/dev/null
  kubectl -n "$ns" create configmap "drop-$day" --from-file="$tmp/drop/$day/"
done
kubectl -n "$ns" delete secret partner-key --ignore-not-found >/dev/null
kubectl -n "$ns" create secret generic partner-key --from-file="$root/lab10/keys/partner-bank.pub.asc"
kubectl -n "$ns" get configmaps,secrets
