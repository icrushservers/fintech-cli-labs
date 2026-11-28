# Lecture 10 homework

## X1 · Harden it (script)
Bring `lab09/morning_report.sh` up to tonight's standard:
- `set -euo pipefail`, `umask 077`, argument checking (exit 2 with a usage message on stderr).
- Exit 3 if the day's `MANIFEST.sha256` doesn't verify. Report numbers only from verified files.
- A timestamped log line per step in `logs/morning_report_<date>.log`, and an EXIT trap that logs `done` or `failed with exit N`.
- `shellcheck lab09/morning_report.sh` prints nothing.
- A crontab line that runs it at 07:15 on weekdays for the previous day.

## X2 · Runbook (one page)
Operations will run `eod_recon.sh` without you. Write `lab10/RUNBOOK.md`:
- What the job does, when it runs, what it reads, what it writes, and where the log is.
- For **each exit code** (0, 2, 3, 4, 5, anything else): what it means, what the operator checks, what they do, who they call.
- How to rerun safely for a given date (and why it is safe).
- What must **never** be done (e.g. editing files in `drop/`, deleting the lock file, sending an unverified file).

## X3 · Practice questions
1. A script prints `ERROR: totals don't match` and then ends normally. What does cron or Databricks Jobs conclude?
   A. The job failed B. The job succeeded (exit 0) C. The job should be retried D. Nothing: schedulers read the log
2. Which umask makes new files 600 and new directories 700?
   A. 022 B. 027 C. 700 D. 077
3. Under `set -euo pipefail`, which line stops the script when the pattern isn't found?
   A. `count=$(grep -c TWTR fix.log)` B. `if grep -q TWTR fix.log; then echo hit; fi` C. `grep -q TWTR fix.log || echo none` D. `! grep -q TWTR fix.log`
4. A directory has mode 700 and a file inside it has mode 400 (both yours). What can you do to the file?
   A. Edit it in place B. Nothing at all C. Delete it or replace it with `cp -f`, but not write to it D. Only rename it within the directory
5. Which signal can't be caught, so your EXIT trap doesn't run?
   A. SIGINT B. SIGTERM C. SIGHUP D. SIGKILL
6. You must send a file that only the partner bank can read. You encrypt with:
   A. your private key B. the partner's public key C. your public key D. the partner's private key
7. Why does the lab build the package in a temporary directory and then `mv` it into `outbound/<date>`?
   A. So readers never see a half-written day, and reruns replace it cleanly B. mv is faster than cp C. gpg can only write to /tmp D. To save disk space
8. Which crontab line runs at 06:40 on weekdays and passes yesterday's date correctly?
   A. `40 6 * * 1-5 ./eod.sh $(date -d yesterday +%F)` B. `6 40 * * 1-5 cd /srv/eod && ./eod.sh` C. `40 6 * * 1-5 cd /srv/eod && ./eod.sh "$(date -d yesterday +\%F)" >> logs/cron.log 2>&1` D. `40 6 1-5 * * cd /srv/eod && ./eod.sh`
9. Where should a job's API token come from?
   A. A variable at the top of the script B. A secret manager (or a 600 file outside the repository) C. A command-line argument D. The crontab line
10. `sha256sum --check MANIFEST.sha256` passes. What does that prove?
   A. The sender is who they claim to be B. The files are encrypted C. The control totals match D. The files match what the manifest describes
