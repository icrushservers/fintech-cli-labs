#!/usr/bin/env bash
# Lab 9 checker.  Usage: ./lab09/check.sh            (all tasks)
#                        ./lab09/check.sh t2 t3      (some tasks)
# Each answers/<task>.sh runs inside drop/2026-12-01. Its output is compared after trimming
# each line and squeezing runs of spaces, so `uniq -c` padding doesn't matter. Order matters.
set -u
here=$(cd "$(dirname "$0")" && pwd)
drop="$here/../drop/2026-12-01"
[[ $# -gt 0 ]] && tasks=("$@") || tasks=(t1 t2 t3 t4 t5 t6 s1 s2 s3)
pass=0
for t in "${tasks[@]}"; do
  f="$here/answers/$t.sh"
  read -r _ want lines < <(grep "^$t " "$here/.expected") || { echo "?? unknown task $t"; continue; }
  if ! grep -qv '^[[:space:]]*\(#.*\)\?$' "$f" 2>/dev/null; then
    printf '%-3s --   not started\n' "$t"; continue
  fi
  out=$(cd "$drop" && timeout 20 bash "$f" 2>&1 | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/ /g' | grep -v '^$')
  got=$(printf '%s\n' "$out" | sha256sum | cut -c1-64)
  n=$(printf '%s\n' "$out" | grep -c .)
  if [[ $got == "$want" ]]; then
    printf '%-3s PASS\n' "$t"; pass=$((pass + 1))
  else
    printf '%-3s FAIL  (%s line(s) of output; expected %s)\n' "$t" "$n" "$lines"
    printf '%s\n' "$out" | head -3 | sed 's/^/       > /'
  fi
done
echo "passed $pass of ${#tasks[@]}"
