#!/usr/bin/env bash
# Lab 12 checker. Usage: ./lab12/check.sh [t1 t2 t3 t4 t5 t6]
# Reads the state of your minikube cluster (namespace fintech) with kubectl; changes nothing.
set -u
[[ $# -gt 0 ]] && tasks=("$@") || tasks=(t1 t2 t3 t4 t5 t6)
pass=0; total=0
ok()  { printf '   ok    %s\n' "$1"; }
bad() { printf '   FAIL  %s\n' "$1"; fail=1; }
k()   { kubectl -n fintech "$@" 2>/dev/null; }
kj()  { k get "$@" -o json || echo '{}'; }

kubectl version --request-timeout=5s >/dev/null 2>&1 || { echo "Can't reach a cluster. Start it: minikube start --driver=docker --cpus=2 --memory=3g"; exit 1; }

t1() {
  local n; n=$(kubectl get nodes -o json 2>/dev/null | jq '[.items[] | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length')
  [[ ${n:-0} -ge 1 ]] && ok "cluster has $n Ready node(s)" || bad "no Ready node (kubectl get nodes)"
  local lab; lab=$(kubectl get namespace fintech -o json 2>/dev/null | jq -r '.metadata.labels["pod-security.kubernetes.io/enforce"] // empty')
  [[ $lab == restricted ]] && ok "namespace fintech enforces the restricted Pod Security Standard" || bad "namespace fintech missing, or not labelled pod-security.kubernetes.io/enforce=restricted"
  if command -v minikube >/dev/null; then
    local imgs; imgs=$(minikube image ls 2>/dev/null)
    grep -q 'fintech/rates-api:1.0' <<<"$imgs" && grep -q 'fintech/eod:1.0' <<<"$imgs" \
      && ok "images loaded into the cluster" || bad "images not in the cluster: ./lab12/setup-images.sh"
  fi
}
t2() {
  local d; d=$(kj deploy rates-api)
  [[ $(jq -r '.kind // empty' <<<"$d") == Deployment ]] || { bad "no Deployment rates-api in namespace fintech"; return; }
  local want ready; want=$(jq '.spec.replicas' <<<"$d"); ready=$(jq '.status.readyReplicas // 0' <<<"$d")
  [[ $want -ge 2 ]] && ok "replicas: $want" || bad "replicas is $want (want at least 2)"
  [[ $ready -eq $want ]] && ok "$ready/$want pods ready" || bad "$ready/$want pods ready (kubectl get pods; kubectl describe rs)"
  jq -e '.spec.template.spec.containers[0] | .readinessProbe.httpGet.path == "/health" and .livenessProbe.httpGet.path == "/health"' <<<"$d" >/dev/null \
    && ok "readiness and liveness probes on /health" || bad "need readinessProbe and livenessProbe httpGet /health"
  jq -e '.spec.template.spec.containers[0].securityContext | .allowPrivilegeEscalation == false and .readOnlyRootFilesystem == true and ((.capabilities.drop // []) | index("ALL"))' <<<"$d" >/dev/null \
    && ok "container securityContext hardened" || bad "container securityContext: allowPrivilegeEscalation false, readOnlyRootFilesystem true, drop ALL"
  [[ $(kj svc rates-api | jq -r '[.spec.ports[] | select(.port == 80)] | length') == 1 ]] && ok "Service rates-api on port 80" || bad "Service rates-api with port 80 missing"
  local eur; eur=$(k exec deploy/rates-api -- python -c "import json,urllib.request; print(json.load(urllib.request.urlopen('http://rates-api/rates?date=2026-12-01'))['rates']['EUR'])")
  [[ $eur == 0.9432 ]] && ok "http://rates-api answers inside the cluster: EUR 0.9432" || bad "GET http://rates-api/rates?date=2026-12-01 from inside the cluster failed"
}
t3() {
  local d; d=$(kj deploy rates-api)
  local rev img want ready
  rev=$(jq -r '.metadata.annotations["deployment.kubernetes.io/revision"] // 0' <<<"$d")
  img=$(jq -r '.spec.template.spec.containers[0].image // empty' <<<"$d")
  want=$(jq '.spec.replicas // 0' <<<"$d"); ready=$(jq '.status.readyReplicas // 0' <<<"$d")
  [[ $want -ge 3 && $ready -eq $want ]] && ok "scaled to $want, all ready" || bad "want at least 3 replicas, all ready (now $ready/$want)"
  [[ $rev -ge 3 ]] && ok "rollout history has $rev revisions (release, bad release, undo)" || bad "revision is $rev: do the 1.1 release, the 9.9 release and the undo"
  [[ $img =~ ^fintech/rates-api:1\.[01]$ ]] && ok "running a good image ($img), not the broken 9.9" || bad "image is $img: roll back (kubectl rollout undo)"
  k rollout status deploy/rates-api --timeout=5s >/dev/null && ok "rollout complete" || bad "rollout not complete"
}
t4() {
  local day
  for day in 2026-12-01 2026-12-02; do
    [[ $(kj configmap "drop-$day" | jq -r '.data["MANIFEST.sha256"] // empty' | wc -l) -ge 6 ]] \
      && ok "ConfigMap drop-$day holds the drop" || bad "ConfigMap drop-$day missing: ./lab12/make-drop-configmaps.sh"
  done
  [[ -n $(kj secret partner-key | jq -r '.data["partner-bank.pub.asc"] // empty') ]] && ok "Secret partner-key holds partner-bank.pub.asc" || bad "Secret partner-key missing"
  local url; url=$(kj configmap eod-config | jq -r '.data.RATES_URL // empty')
  [[ $url =~ ^http://rates-api(\.fintech(\.svc(\.cluster\.local)?)?)?(:80)?/?$ ]] && ok "eod-config RATES_URL=$url" || bad "eod-config needs RATES_URL=http://rates-api (got '${url}')"
}
t5() {
  local j1 j2 p2 code
  j1=$(kj job eod-day1); j2=$(kj job eod-day2)
  [[ $(jq '.status.succeeded // 0' <<<"$j1") == 1 ]] && ok "Job eod-day1 completed" || bad "Job eod-day1 not complete (kubectl get jobs; kubectl logs job/eod-day1)"
  k logs job/eod-day1 | grep -q 'approved_usd_equiv=119392.49' && ok "eod-day1 logs show approved_usd_equiv=119392.49" || bad "eod-day1 logs lack approved_usd_equiv=119392.49"
  jq -e '[.spec.podFailurePolicy.rules[]? | select(.action == "FailJob") | .onExitCodes.values[]?] | (index(3) != null) and (index(4) != null)' <<<"$j2" >/dev/null \
    && ok "podFailurePolicy: FailJob on exit codes 3 and 4" || bad "eod-day2 needs a podFailurePolicy rule FailJob on exit codes 2, 3, 4"
  [[ $(jq -r '[.status.conditions[]? | select(.type == "Failed" and .status == "True") | .reason] | first // empty' <<<"$j2") == PodFailurePolicy* ]] \
    && ok "eod-day2 failed by policy (no pointless retries)" || bad "eod-day2 should be Failed with reason PodFailurePolicy"
  [[ $(jq '.status.failed // 0' <<<"$j2") == 1 ]] && ok "exactly one failed pod" || bad "eod-day2 failed $(jq '.status.failed // 0' <<<"$j2") times (want 1: no retries)"
  p2=$(k get pods -l job-name=eod-day2 -o json); [[ -n $p2 ]] || p2='{"items":[]}'
  code=$(jq '[.items[].status.containerStatuses[]? | .state.terminated.exitCode] | first // empty' <<<"$p2")
  [[ $code == 3 ]] && ok "the pod exited 3 (checksum mismatch, Lecture 10)" || bad "eod-day2 pod exit code is '${code}' (want 3)"
}
t6() {
  local c; c=$(kj cronjob eod-recon)
  [[ $(jq -r '.spec.schedule // empty' <<<"$c") == "40 6 * * 1-5" ]] && ok "schedule 40 6 * * 1-5" || bad "schedule should be \"40 6 * * 1-5\""
  [[ $(jq -r '.spec.timeZone // empty' <<<"$c") == America/Chicago ]] && ok "timeZone America/Chicago" || bad "timeZone should be America/Chicago"
  [[ $(jq -r '.spec.concurrencyPolicy // empty' <<<"$c") == Forbid ]] && ok "concurrencyPolicy Forbid" || bad "concurrencyPolicy should be Forbid"
  local n; n=$(kj jobs | jq '[.items[] | select(any(.metadata.ownerReferences[]?; .kind == "CronJob" and .name == "eod-recon")) | select(.status.succeeded == 1)] | length')
  [[ ${n:-0} -ge 1 ]] && ok "a Job from the CronJob completed" || bad "run it now: kubectl -n fintech create job eod-manual --from=cronjob/eod-recon"
}

for t in "${tasks[@]}"; do
  fail=0; total=$((total + 1)); echo "$t"
  "$t"
  [[ $fail == 0 ]] && { pass=$((pass + 1)); echo "   PASS"; }
done
echo "passed $pass of $total"
