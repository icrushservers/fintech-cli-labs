#!/usr/bin/env bash
# eod_recon.sh: verify, reconcile, mask and package one business day's overnight drop.
#
# Usage:   ./lab10/eod_recon.sh YYYY-MM-DD          (run from the repository root)
# Env:     DROP_ROOT (default ./drop)  OUT_ROOT (default ./outbound)  LOG_DIR (default ./logs)
#          RECIPIENT (default partner-bank@example.com)
# Exit:    0 ok · 2 usage · 3 checksum mismatch · 4 reconciliation mismatch · 5 already running
#
# Work through the TODOs in order; ./lab10/check.sh tN tells you when each task passes.

# TODO T2: make the script stop on errors, unset variables and failed pipes.
# TODO T5: make every file and directory this script creates owner-only (one command).
#          umask is only a default: a default ACL on a folder overrides it, and the repository
#          folder in a Codespace has one. So T5 also sets modes explicitly (two more TODOs below).

DROP_ROOT=${DROP_ROOT:-./drop}
OUT_ROOT=${OUT_ROOT:-./outbound}
LOG_DIR=${LOG_DIR:-./logs}
RECIPIENT=${RECIPIENT:-partner-bank@example.com}

usage() { echo "usage: $(basename "$0") YYYY-MM-DD" >&2; exit 2; }

# TODO T2: call usage unless there is exactly one argument that looks like YYYY-MM-DD.
#          Hint: [[ $# -eq 1 && $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]

day=$1
ymd=${day//-/}                 # 2026-12-01 -> 20261201
src="$DROP_ROOT/$day"
[[ -d $src ]] || { echo "no drop for $day in $DROP_ROOT" >&2; exit 2; }

mkdir -p "$LOG_DIR" "$OUT_ROOT"
log_file="$LOG_DIR/eod_recon_$day.log"
# TODO T5: chmod the two directories to 700, then create "$log_file" (touch) and chmod it to 600.
log() { printf '%s %s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" | tee -a "$log_file" >&2; }

# TODO T5: allow only one run at a time. Open file descriptor 9 on "$LOG_DIR/.eod_recon.lock"
#          and take a non-blocking flock on it; if that fails, log an ERROR and exit 5.

work=$(mktemp -d)
# TODO T5: add an EXIT trap that removes "$work" and logs "done" on success or
#          "failed with exit N" otherwise.  Hint: trap 'rc=$?; ...' EXIT

log INFO "start business_date=$day src=$src"

# ---- 1. checksums ------------------------------------------------------------------------
# TODO T3: inside "$src", check every file against MANIFEST.sha256 (quietly).
#          On a mismatch: log an ERROR and exit 3. On success: log INFO "checksums ok".

# ---- 2. reconcile against the sender's control totals -----------------------------------
ctl() { grep "^$1=" "$src/control_$ymd.txt" | cut -d= -f2; }      # e.g. ctl card_txns_rows
bad=0
check() {   # name expected actual
  if [[ $2 == "$3" ]]; then log INFO "recon ok $1=$3"
  else log ERROR "recon MISMATCH $1 expected=$2 actual=$3"; bad=1; fi
}
# TODO T3: compute from the files (reuse your Lab 9 pipelines):
#   rows    data rows in card_txns_$ymd.csv
#   cents   sum of the amount column, in cents (integer arithmetic: 12.34 -> 1234)
#   entries number of ACH entry records (lines starting with 6)
#   debit   ACH cents for transaction code 27      credit  ACH cents for code 22
# then call check for each of the five control keys, and exit 4 if bad is 1.
#   check card_txns_rows "$(ctl card_txns_rows)" "$rows"   ... and so on

# ---- 3. build the package in "$work" -------------------------------------------------------
# TODO T4: (a) eod_summary_$ymd.csv with header currency,approved_count,approved_amount
#              and one row per currency for APPROVED transactions, sorted (EUR,458,25801.09 ...)
#          (b) cardauth_$ymd.masked.log.gz: the app log with every 16-digit number replaced by
#              12 X's plus its last 4 digits, gzipped with gzip -n
#          (c) encrypt the summary for "$RECIPIENT" to eod_summary_$ymd.csv.gpg, then delete
#              the plain-text summary.  Hint: gpg --batch --yes --trust-model always ...
#          (d) SHA256SUMS listing the files in "$work"
# TODO T5: chmod every file in "$work" to 600 and "$work" itself to 700.

# ---- 4. publish ----------------------------------------------------------------------------
# TODO T4: move "$work" to "$OUT_ROOT/$day" so a rerun replaces the old directory and nobody
#          ever sees a half-written one (move to "$dest.tmp" first, then swap).
#          Finish with: log INFO "published $dest"
