#!/usr/bin/env bash
# eod_recon.sh: verify, reconcile, mask and package one business day's overnight drop.
#
# Usage:   eod_recon.sh YYYY-MM-DD
# Env:     DROP_ROOT (default ./drop)  OUT_ROOT (default ./outbound)  LOG_DIR (default ./logs)
#          RECIPIENT (default partner-bank@example.com)
#          RATES_URL (optional, e.g. http://rates-api:8080): adds fx_rates_used.json and a USD total
# Exit:    0 ok · 2 usage · 3 checksum mismatch · 4 reconciliation mismatch · 5 already running
#          6 rates service unavailable (only when RATES_URL is set)
# Lecture 11 version: same as the Lecture 10 solution plus the optional RATES_URL step.
set -euo pipefail
umask 077                                   # everything we create: owner-only

DROP_ROOT=${DROP_ROOT:-./drop}
OUT_ROOT=${OUT_ROOT:-./outbound}
LOG_DIR=${LOG_DIR:-./logs}
RECIPIENT=${RECIPIENT:-partner-bank@example.com}

usage() { echo "usage: $(basename "$0") YYYY-MM-DD" >&2; exit 2; }
[[ $# -eq 1 && $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || usage

day=$1
ymd=${day//-/}
src="$DROP_ROOT/$day"
[[ -d $src ]] || { echo "no drop for $day in $DROP_ROOT" >&2; exit 2; }

mkdir -p "$LOG_DIR" "$OUT_ROOT"
# umask doesn't apply under a default ACL (a Codespace's repository folder has one), so set modes explicitly too.
# Only on folders we own: a mounted volume (a Kubernetes emptyDir, say) belongs to root and keeps its own modes.
for d in "$LOG_DIR" "$OUT_ROOT"; do if [[ -O $d ]]; then chmod 700 "$d"; fi; done
log_file="$LOG_DIR/eod_recon_$day.log"
touch "$log_file" && chmod 600 "$log_file"
log() { printf '%s %s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" | tee -a "$log_file" >&2; }

# one run at a time: hold a lock on a file descriptor for the life of the script
exec 9>"$LOG_DIR/.eod_recon.lock"
flock -n 9 || { log ERROR "another run holds the lock"; exit 5; }

work=$(mktemp -d)
trap 'rc=$?; rm -rf "$work"; [[ $rc -eq 0 ]] && log INFO "done" || log ERROR "failed with exit $rc"' EXIT

log INFO "start business_date=$day src=$src"

# 1. checksums: did every file arrive as the sender wrote it?
if ! (cd "$src" && sha256sum --check --quiet MANIFEST.sha256) >>"$log_file" 2>&1; then
  log ERROR "checksum mismatch, see sha256sum output above"
  exit 3
fi
log INFO "checksums ok"

# 2. reconcile against the sender's control totals
ctl() { grep "^$1=" "$src/control_$ymd.txt" | cut -d= -f2; }
read -r rows cents < <(tail -n +2 "$src/card_txns_$ymd.csv" |
  awk -F, '{ n++; split($6, p, "."); c += p[1] * 100 + p[2] } END { printf "%d %d\n", n, c }')
read -r entries debit credit < <(grep '^6' "$src/ach_$ymd.txt" |
  awk '{ n++; a = substr($0, 30, 10) + 0; if (substr($0, 2, 2) == "27") d += a; else c += a }
       END { printf "%d %d %d\n", n, d, c }')
bad=0
check() {   # name expected actual
  if [[ $2 == "$3" ]]; then log INFO "recon ok $1=$3"
  else log ERROR "recon MISMATCH $1 expected=$2 actual=$3"; bad=1; fi
}
check card_txns_rows        "$(ctl card_txns_rows)"        "$rows"
check card_txns_amount_cents "$(ctl card_txns_amount_cents)" "$cents"
check ach_entries           "$(ctl ach_entries)"           "$entries"
check ach_debit_cents       "$(ctl ach_debit_cents)"       "$debit"
check ach_credit_cents      "$(ctl ach_credit_cents)"      "$credit"
(( bad == 0 )) || exit 4

# 3. build the package in a scratch directory
awk -F, 'NR > 1 && $8 == "APPROVED" { n[$7]++; split($6, p, "."); c[$7] += p[1] * 100 + p[2] }
         END { for (k in n) printf "%s,%d,%d.%02d\n", k, n[k], c[k] / 100, c[k] % 100 }' \
  "$src/card_txns_$ymd.csv" | sort > "$work/body.csv"
{ echo "currency,approved_count,approved_amount"; cat "$work/body.csv"; } > "$work/eod_summary_$ymd.csv"

sed -E 's/[0-9]{12}([0-9]{4})/XXXXXXXXXXXX\1/g' "$src/cardauth_$ymd.log" | gzip -n > "$work/cardauth_$ymd.masked.log.gz"
log INFO "masked $(grep -cE '[0-9]{16}' "$src/cardauth_$ymd.log") log lines with 16-digit numbers"

if [[ -n ${RATES_URL:-} ]]; then          # Lecture 11: ask the rates-api container for the day's FX rates
  if ! curl -sf --retry 5 --retry-connrefused --retry-delay 1 "$RATES_URL/rates?date=$day" > "$work/fx_rates_used.json"; then
    log ERROR "rates service unavailable at $RATES_URL"
    exit 6
  fi
  eur=$(jq -r '.rates.EUR' "$work/fx_rates_used.json"); gbp=$(jq -r '.rates.GBP' "$work/fx_rates_used.json")
  usd=$(awk -F, -v eur="$eur" -v gbp="$gbp" '{ t += ($1 == "EUR") ? $3 / eur : ($1 == "GBP") ? $3 / gbp : $3 }
                                             END { printf "%.2f", t }' "$work/body.csv")
  log INFO "fx EUR=$eur GBP=$gbp approved_usd_equiv=$usd"
fi

gpg --batch --yes --quiet --trust-model always --recipient "$RECIPIENT" \
    --output "$work/eod_summary_$ymd.csv.gpg" --encrypt "$work/eod_summary_$ymd.csv"
rm "$work/eod_summary_$ymd.csv" "$work/body.csv"
(cd "$work" && sha256sum -- * > SHA256SUMS)
chmod 600 "$work"/*; chmod 700 "$work"     # owner-only even under a default ACL

# 4. publish atomically: readers never see a half-written day; reruns replace it
dest="$OUT_ROOT/$day"
rm -rf "$dest.tmp"
mv "$work" "$dest.tmp"
rm -rf "$dest"
mv "$dest.tmp" "$dest"
log INFO "published $dest ($(ls "$dest" | wc -l) files)"
