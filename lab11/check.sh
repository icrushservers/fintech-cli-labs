#!/usr/bin/env bash
# Lab 11 checker. Usage: ./lab11/check.sh [t1 t2 t3 t4 t5 t6]
# Needs Docker (docker-in-docker in the course container, or Docker Desktop). Works on fresh copies of the
# drop (regenerated with tools/data_gen.py), so your own drop/, outbound/ and logs/ aren't touched.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
[[ $# -gt 0 ]] && tasks=("$@") || tasks=(t1 t2 t3 t4 t5 t6)
pass=0; total=0
ok()  { printf '   ok    %s\n' "$1"; }
bad() { printf '   FAIL  %s\n' "$1"; fail=1; }

docker info >/dev/null 2>&1 || { echo "Docker isn't reachable (docker info failed). Start Docker / rebuild the container."; exit 1; }

scratch() {                       # pristine drop + empty outbound/logs, owned by you
  tmp=$(mktemp -d)
  python3 "$root/tools/data_gen.py" "$tmp" >/dev/null
  mkdir -p "$tmp/outbound" "$tmp/logs"
}
run_eod() {                       # run_eod <extra docker args...> -- <date>
  local extra=() ; while [[ $1 != -- ]]; do extra+=("$1"); shift; done; shift
  docker run --rm --user "$(id -u):$(id -g)" "${extra[@]}" \
    -v "$tmp/drop:/data/drop:ro" -v "$tmp/outbound:/data/outbound" -v "$tmp/logs:/data/logs" \
    -v "$root/lab10/keys:/keys:ro" fintech/eod:1.0 "$@" >"$tmp/out.txt" 2>&1
  echo $?
}
img_user() { docker image inspect -f '{{.Config.User}}' "$1" 2>/dev/null; }

t1() {
  docker image inspect hello-world >/dev/null 2>&1 && ok "hello-world image pulled (you ran it)" || bad "run: docker run hello-world"
  local img; img=$(docker container inspect -f '{{.Config.Image}}' explorer 2>/dev/null)
  [[ $img == ubuntu:24.04 ]] && ok "container 'explorer' exists, from ubuntu:24.04" || bad "no container named explorer from ubuntu:24.04 (got '${img:-none}')"
  [[ $(docker container inspect -f '{{.State.Running}}' explorer 2>/dev/null) == false ]] && ok "explorer has exited (stopped, not removed)" || bad "explorer should be stopped (exit the shell), not running or removed"
  [[ $(docker cp explorer:/root/notes.txt - 2>/dev/null | tar -xO 2>/dev/null) == *"containers are processes"* ]] \
    && ok "/root/notes.txt is still inside the stopped container" || bad "explorer:/root/notes.txt should contain 'containers are processes'"
}
t2() {
  docker image inspect fintech/rates-api:1.0 >/dev/null 2>&1 || { bad "no image fintech/rates-api:1.0 (docker build -t fintech/rates-api:1.0 lab11/rates-api)"; return; }
  ok "image fintech/rates-api:1.0 exists"
  local u; u=$(img_user fintech/rates-api:1.0)
  [[ -n $u && $u != 0 && $u != root && $u != 0:0 ]] && ok "runs as a non-root user ($u)" || bad "image runs as root (add USER)"
  [[ -n $(docker image inspect -f '{{if .Config.Healthcheck}}yes{{end}}' fintech/rates-api:1.0) ]] && ok "has a HEALTHCHECK" || bad "no HEALTHCHECK"
  local c; c=$(docker run -d -p 127.0.0.1::8080 fintech/rates-api:1.0 2>/dev/null) || { bad "container won't start"; return; }
  local port; port=$(docker port "$c" 8080/tcp | head -1 | sed 's/.*://')
  local i r=""; for i in $(seq 1 20); do r=$(curl -sf "127.0.0.1:$port/rates?date=2026-12-01" 2>/dev/null) && break; sleep 0.5; done
  [[ $(jq -r '.rates.EUR' <<<"$r" 2>/dev/null) == 0.9432 ]] && ok "published port answers: EUR 0.9432 on 2026-12-01" || bad "GET /rates?date=2026-12-01 on the published port failed"
  [[ $(curl -s -o /dev/null -w '%{http_code}' "127.0.0.1:$port/rates?date=2030-01-01") == 404 ]] && ok "unknown date -> 404" || bad "unknown date should be 404"
  docker logs "$c" 2>&1 | grep -q 'GET /rates' && ok "requests show up in docker logs" || bad "no request lines in docker logs"
  docker rm -f "$c" >/dev/null
}
t3() {
  docker image inspect fintech/eod:1.0 >/dev/null 2>&1 || { bad "no image fintech/eod:1.0 (docker build -t fintech/eod:1.0 lab11/eod)"; return; }
  ok "image fintech/eod:1.0 exists"
  local u; u=$(img_user fintech/eod:1.0)
  [[ -n $u && $u != 0 && $u != root ]] && ok "image user is non-root ($u)" || bad "image runs as root"
  [[ $(docker image inspect -f '{{json .Config.Entrypoint}}' fintech/eod:1.0) == '["/app/entrypoint.sh"]' ]] && ok "ENTRYPOINT is /app/entrypoint.sh (exec form)" || bad "ENTRYPOINT should be [\"/app/entrypoint.sh\"]"
  scratch
  rc=$(run_eod -- 2026-12-01); [[ $rc == 0 && $(ls "$tmp/outbound/2026-12-01" 2>/dev/null | wc -l) == 3 ]] && ok "day 1 -> exit 0, 3 files in outbound" || { bad "day 1 -> exit $rc"; tail -3 "$tmp/out.txt" | sed 's/^/         /'; }
  rc=$(run_eod -- 2026-12-02); [[ $rc == 3 ]] && ok "day 2 -> exit 3: the container returns the script's exit code" || bad "day 2 -> exit $rc (want 3)"
  rc=$(run_eod -- ); [[ $rc == 2 ]] && ok "no date -> exit 2 (usage)" || bad "no date -> exit $rc (want 2)"
}
t4() {
  local f="$here/compose.yaml" p=l12check
  scratch
  export OUT_DIR="$tmp" DROP_DIR="$tmp/drop" RATES_PORT=18089 HOST_UID=$(id -u) HOST_GID=$(id -g)
  docker compose -f "$f" --profile job config -q 2>/dev/null && ok "compose.yaml is valid" || { bad "docker compose config fails"; return; }
  local cfg; cfg=$(docker compose -f "$f" --profile job config --format json 2>/dev/null)
  [[ $(jq -r '.services.eod.environment.RATES_URL // empty' <<<"$cfg") == http://rates-api:8080 ]] && ok "eod reaches the API by service name" || bad "eod needs RATES_URL=http://rates-api:8080"
  [[ $(jq -r '.services.eod.depends_on["rates-api"].condition // empty' <<<"$cfg") == service_healthy ]] && ok "eod waits for rates-api to be healthy" || bad "eod should depend_on rates-api with condition service_healthy"
  docker compose -f "$f" -p $p up -d --wait rates-api >/dev/null 2>&1 && ok "rates-api up and healthy" || bad "rates-api didn't become healthy"
  docker compose -f "$f" -p $p run --rm eod 2026-12-01 >"$tmp/out.txt" 2>&1; rc=$?
  [[ $rc == 0 && -f "$tmp/outbound/2026-12-01/fx_rates_used.json" ]] && ok "compose run eod -> exit 0, fx_rates_used.json in the package" || { bad "compose run eod -> exit $rc"; tail -3 "$tmp/out.txt" | sed 's/^/         /'; }
  grep -q 'approved_usd_equiv=119392.49' "$tmp/logs/eod_recon_2026-12-01.log" 2>/dev/null && ok "log shows approved_usd_equiv=119392.49 (Lab 9 S3)" || bad "log lacks approved_usd_equiv=119392.49"
  docker compose -f "$f" -p $p down >/dev/null 2>&1
}
t5() {
  local f="$here/compose.yaml" cfg
  cfg=$(OUT_DIR=/tmp docker compose -f "$f" --profile job config --format json 2>/dev/null)
  local e; e=$(jq -c '.services.eod' <<<"$cfg")
  [[ $(jq -r '.read_only // false' <<<"$e") == true ]] && ok "read_only: true" || bad "eod needs read_only: true"
  jq -e '.tmpfs // [] | map(tostring) | any(startswith("/tmp"))' <<<"$e" >/dev/null && ok "tmpfs at /tmp" || bad "eod needs a tmpfs at /tmp"
  jq -e '.cap_drop // [] | index("ALL")' <<<"$e" >/dev/null && ok "cap_drop: [ALL]" || bad "eod needs cap_drop: [ALL]"
  jq -e '.security_opt // [] | any(startswith("no-new-privileges"))' <<<"$e" >/dev/null && ok "no-new-privileges" || bad "eod needs security_opt no-new-privileges:true"
  [[ $(jq -r '.mem_limit // .deploy.resources.limits.memory // empty' <<<"$e") =~ ^(268435456|256[mM])$ ]] && ok "256m memory limit" || bad "eod needs mem_limit: 256m"
  scratch
  rc=$(run_eod --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges --memory 256m --network none -- 2026-12-01)
  [[ $rc == 0 ]] && ok "image runs hardened: read-only, no capabilities, no network -> exit 0" || bad "hardened run -> exit $rc"
}
t6() {
  docker image inspect fintech/eod:1.0 >/dev/null 2>&1 || { bad "build fintech/eod:1.0 first"; return; }
  local want got; want=$(docker image inspect -f '{{.Id}}' fintech/eod:1.0)
  got=$(grep -v '^[[:space:]]*#' "$here/answers/t6.txt" 2>/dev/null | grep -o 'sha256:[0-9a-f]\{64\}' | head -1)
  [[ $got == "$want" ]] && ok "answers/t6.txt has the image ID ($want)" || bad "answers/t6.txt: want $want"
  local hits; hits=$(docker run --rm --entrypoint find fintech/eod:1.0 / -xdev \( -path /usr/share -o -path /usr/lib -o -path /etc/apt -o -path /proc \) -prune \
          -o \( -name '*.asc' -o -name '*.gpg' -o -name '.env' \) -print 2>/dev/null | wc -l)   # skips the OS's own signing keys
  [[ $hits == 0 ]] && ok "no keys, .gpg or .env files baked into the image" || bad "found $hits key/secret-looking files in the image"
  docker history --no-trunc fintech/eod:1.0 2>/dev/null | grep -qiE 'PRIVATE KEY|PASSWORD=|TOKEN=' && bad "image history contains a secret-looking string" || ok "image history has no secret-looking strings"
}

for t in "${tasks[@]}"; do
  fail=0; total=$((total + 1)); echo "$t"
  "$t"
  [[ $fail == 0 ]] && { pass=$((pass + 1)); echo "   PASS"; }
done
echo "passed $pass of $total"
