#!/usr/bin/env bash
# Lab 10 checker. Usage: ./lab10/check.sh [t1 t2 t3 t4 t5 t6]
# Runs your script against a scratch copy of the drop (your real outbound/ and logs/ are untouched).
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
script="$here/eod_recon.sh"
[[ $# -gt 0 ]] && tasks=("$@") || tasks=(t1 t2 t3 t4 t5 t6)
pass=0; total=0

ok()   { printf '   ok    %s\n' "$1"; }
bad()  { printf '   FAIL  %s\n' "$1"; fail=1; }

sandbox() {             # fresh copy of the drop in $tmp, separate GnuPG home with the public key
  tmp=$(mktemp -d)
  cp -a "$root/drop" "$root/resend" "$tmp/"
  chmod -R u+w "$tmp"
  export GNUPGHOME="$tmp/.gnupg"; mkdir -m 700 "$GNUPGHOME"
  gpg --batch --quiet --import "$here/keys/partner-bank.pub.asc" 2>/dev/null
  export DROP_ROOT="$tmp/drop" OUT_ROOT="$tmp/outbound" LOG_DIR="$tmp/logs"
}
run() { (cd "$tmp" && timeout 60 bash "$script" "$@" >"$tmp/stdout" 2>"$tmp/stderr"); echo $?; }

luhn_hits() {   # count Luhn-valid 16-digit numbers on stdin
  grep -oE '[0-9]{16}' | awk '{ s = 0; for (i = 16; i >= 1; i--) { d = substr($0, i, 1) + 0
       if ((16 - i) % 2 == 1) { d *= 2; if (d > 9) d -= 9 } s += d } if (s % 10 == 0) n++ } END { print n + 0 }'
}

t1() {
  local d f
  d=$(find "$root/drop" "$root/resend" -type d ! -perm 700 | head -3)
  f=$(find "$root/drop" "$root/resend" -type f ! -perm 400 | head -3)
  [[ -z $d ]] && ok "every directory under drop/ and resend/ is 700" || bad "not 700: $d"
  [[ -z $f ]] && ok "every file under drop/ and resend/ is 400" || bad "not 400: $f"
}
t2() {
  sandbox
  head -20 "$script" | grep -q 'set -euo pipefail' && ok "set -euo pipefail" || bad "set -euo pipefail missing near the top"
  rc=$(run); [[ $rc == 2 ]] && ok "no arguments -> exit 2" || bad "no arguments -> exit $rc (want 2)"
  grep -qi usage "$tmp/stderr" && ok "usage message on stderr" || bad "no usage message on stderr"
  rc=$(run 2026-12-1); [[ $rc == 2 ]] && ok "bad date -> exit 2" || bad "2026-12-1 -> exit $rc (want 2)"
  rc=$(run 2026-12-01 extra); [[ $rc == 2 ]] && ok "two arguments -> exit 2" || bad "two arguments -> exit $rc (want 2)"
}
t3() {
  sandbox
  rc=$(run 2026-12-02); [[ $rc == 3 ]] && ok "day 2 as received -> exit 3 (ACH checksum)" || bad "day 2 as received -> exit $rc (want 3)"
  cp -f "$tmp/resend/2026-12-02/ach_20261202.txt" "$tmp/drop/2026-12-02/"
  rc=$(run 2026-12-02); [[ $rc == 4 ]] && ok "day 2 after the re-send -> exit 4 (row lost upstream)" || bad "day 2 after re-send -> exit $rc (want 4)"
  grep -q 'MISMATCH card_txns_rows expected=2350 actual=2349' "$tmp/logs/eod_recon_2026-12-02.log" 2>/dev/null \
    && ok "log names the row-count mismatch" || bad "log lacks 'recon MISMATCH card_txns_rows expected=2350 actual=2349'"
  rc=$(run 2026-12-01); [[ $rc != 3 && $rc != 4 ]] && ok "day 1 passes checksums and reconciliation (exit $rc)" || bad "day 1 -> exit $rc"
  [[ $(grep -c 'recon ok' "$tmp/logs/eod_recon_2026-12-01.log" 2>/dev/null) == 5 ]] && ok "five 'recon ok' lines for day 1" || bad "want five 'recon ok' lines for day 1"
}
t4() {
  sandbox
  rc=$(run 2026-12-01); [[ $rc == 0 ]] && ok "day 1 -> exit 0" || { bad "day 1 -> exit $rc"; sed 's/^/         /' "$tmp/stderr" | tail -3; return; }
  out="$tmp/outbound/2026-12-01"
  [[ $(ls "$out" 2>/dev/null | LC_ALL=C sort | tr '\n' ' ') == "SHA256SUMS cardauth_20261201.masked.log.gz eod_summary_20261201.csv.gpg " ]] \
    && ok "outbound/2026-12-01 has exactly the three files" || bad "outbound/2026-12-01 has: $(ls "$out" 2>/dev/null | tr '\n' ' ')"
  (cd "$out" && sha256sum --check --quiet SHA256SUMS 2>/dev/null) && ok "SHA256SUMS verifies" || bad "SHA256SUMS does not verify"
  local G; G=$(mktemp -d); chmod 700 "$G"
  GNUPGHOME=$G gpg --batch --quiet --import "$here/.checker/partner-bank.sec.asc" 2>/dev/null
  got=$(GNUPGHOME=$G gpg --batch --quiet --decrypt "$out/eod_summary_20261201.csv.gpg" 2>/dev/null | sha256sum | cut -c1-64)
  [[ $got == 0d1dc80cb58eea9f0253d5dcf13e24e8ff9f26f5fd9e149542131de2c0fd35b7 ]] && ok "partner bank can decrypt the expected summary" || bad "decrypted summary is not the expected one"
  n=$(zcat "$out/cardauth_20261201.masked.log.gz" 2>/dev/null | wc -l)
  [[ $n == $(wc -l < "$tmp/drop/2026-12-01/cardauth_20261201.log") ]] && ok "masked log has every line ($n)" || bad "masked log has $n lines"
  h=$(zcat "$out/cardauth_20261201.masked.log.gz" 2>/dev/null | luhn_hits)
  [[ $h == 0 && $(zcat "$out/cardauth_20261201.masked.log.gz" | grep -c 'XXXXXXXXXXXX3836') == 1 ]] \
    && ok "no card numbers left; C001 shows as XXXXXXXXXXXX3836" || bad "masking: $h Luhn-valid numbers left"
}
t5() {
  sandbox
  rc=$(run 2026-12-01); log="$tmp/logs/eod_recon_2026-12-01.log"
  grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z INFO start' "$log" 2>/dev/null && ok "timestamped start line" || bad "no timestamped 'INFO start' line"
  tail -1 "$log" 2>/dev/null | grep -q 'INFO done' && ok "trap logs 'done' at the end" || bad "last log line is not 'INFO done'"
  rc=$(run 2026-12-01); [[ $rc == 0 && ! -e "$tmp/outbound/2026-12-01.tmp" && $(ls "$tmp/outbound") == 2026-12-01 ]] \
    && ok "rerun -> exit 0, one clean output directory" || bad "rerun -> exit $rc or leftovers in outbound/: $(ls "$tmp/outbound" | tr '\n' ' ')"
  local loose; loose=$( { find "$tmp/outbound" "$tmp/logs" -type f ! -perm 600 ! -name .eod_recon.lock
                          find "$tmp/outbound" -type d ! -perm 700; } | head -5 | while IFS= read -r f; do
                          printf '%s %s; ' "$(stat -c %a "$f")" "${f#"$tmp"/}"; done)
  [[ -z $loose ]] && ok "outputs are owner-only (600 files, 700 dirs)" || bad "outputs readable by others: $loose(umask 077 is not enough under a default ACL: chmod them)"
  ( exec 9>"$tmp/logs/.eod_recon.lock"; flock 9; sleep 4 ) & sleep 0.5
  rc=$(run 2026-12-01); wait
  [[ $rc == 5 ]] && ok "second concurrent run -> exit 5" || bad "concurrent run -> exit $rc (want 5)"
  rc=$(run 2026-12-02); tail -1 "$tmp/logs/eod_recon_2026-12-02.log" | grep -q 'failed with exit 3' \
    && ok "trap logs 'failed with exit 3' on day 2" || bad "day 2 log does not end with 'failed with exit 3'"
}
t6() {
  local line; line=$(grep -v '^[[:space:]]*#' "$here/crontab.txt" | grep -v '^[[:space:]]*$')
  [[ $(printf '%s\n' "$line" | grep -c .) == 1 ]] && ok "exactly one crontab line" || { bad "want exactly one non-comment line"; return; }
  read -r m h dom mon dow rest <<<"$line"
  [[ $m == 40 && $h == 6 ]] && ok "06:40" || bad "time fields are '$m $h' (want 40 6)"
  [[ $dom == '*' && $mon == '*' && $dow == 1-5 ]] && ok "Monday to Friday" || bad "day fields are '$dom $mon $dow'"
  [[ $rest == *eod_recon.sh* && $rest == *'>>'*cron.log*'2>&1'* ]] && ok "runs eod_recon.sh, appends stdout and stderr to logs/cron.log" || bad "command must run eod_recon.sh and end with >> logs/cron.log 2>&1"
  if [[ $rest == *%* ]]; then
    [[ $(printf '%s' "$rest" | sed 's/\\%//g') != *%* ]] && ok "every % escaped as \\%" || bad "unescaped % (cron turns it into a newline)"
  fi
  [[ $rest == *yesterday* || $rest == *'1 day ago'* ]] && ok "uses the previous day" || bad "business date should be yesterday's"
}

for t in "${tasks[@]}"; do
  fail=0; total=$((total + 1)); echo "$t"
  "$t"
  [[ $fail == 0 ]] && { pass=$((pass + 1)); echo "   PASS"; }
  [[ -n ${tmp:-} ]] && rm -rf "$tmp"; tmp=
done
echo "passed $pass of $total"
