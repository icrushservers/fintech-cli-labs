# Lecture 9 homework

## X1 · Morning report (script)
Write `lab09/morning_report.sh` that takes a business date and prints five lines for that day's drop:

```
$ ./lab09/morning_report.sh 2026-12-01
date 2026-12-01
transactions 2400
approved_usd 72203.64
fix_rejects 14
leaked_pans 4
```
- `transactions`: data rows in the card file. `approved_usd`: approved amount in USD only (no conversion).
- `fix_rejects`: execution reports with 39=8. `leaked_pans`: log lines with a Luhn-valid 16-digit number.
- Build the file names from the date: `day=$1`, then `${day//-/}` gives `20261201`.
- Run it on both days. Write two sentences on what differs for 2026-12-02 and what you'd ask about it.

## X2 · Incident note (one page)
A developer left payload logging on in the authorization service, and the 1 December log contains full card numbers.
Write the note you'd send your manager:
- **What** happened and **how** you found it (paste the exact command).
- **When**: the first and last leaked line, in UTC and in Dallas time.
- **Which** cards (by card ID, never by number). How many?
- **What next** under PCI DSS (Lecture 8; Khraisha pp. 211–212): who must be told, what to fix, what to do with the existing copies.

## X3 · Practice questions
1. Which command shows the last 20 lines of `app.log` and keeps showing new lines as they're written?
   A. `head -20 app.log` B. `less app.log` C. `tail -n 20 -f app.log` D. `cat app.log | tail`
2. You're in `/srv/drop/2026-12-01`. Which path refers to `/srv/drop/2026-12-02/ach.txt`?
   A. `../2026-12-02/ach.txt` B. `./2026-12-02/ach.txt` C. `~/2026-12-02/ach.txt` D. `/2026-12-02/ach.txt`
3. `sort data.csv > data.csv` leaves `data.csv` empty. Why?
   A. sort can't read CSV B. the file is too large C. sort needs `-o` for CSV D. the shell truncates `data.csv` before sort runs
4. Which pipeline counts transactions per card correctly (ignoring the header)?
   A. `cut -d, -f3 f | uniq -c` B. `tail -n +2 f | cut -d, -f3 | sort | uniq -c` C. `cut -d, -f3 f | sort -u` D. `sort f | uniq -c | cut -d, -f3`
5. In a NACHA ACH entry record, the amount is in columns 30–39, in cents. Which extracts it?
   A. `cut -c30-39` B. `cut -d, -f30-39` C. `awk '{print $30}'` D. `cut -c29-38`
6. A FIX log separates fields with the SOH character. Which makes the separators visible?
   A. `cat fix.log` B. `tr '|' '\001' < fix.log` C. `tr '\001' '|' < fix.log` D. `sed 's/SOH/|/g' fix.log`
7. `grep -c APPROVED txns.csv` returns 1 more than expected. The most likely reason?
   A. grep counts the header B. a merchant name contains APPROVED C. grep -c counts characters D. the file has Windows line endings
8. The log timestamp is `2026-12-01T03:30:00Z`. What was the local time in Dallas?
   A. 2026-12-01 09:30 CST B. 2026-12-01 03:30 CST C. 2026-12-01 22:30 CST D. 2026-11-30 21:30 CST
9. Which is the best tool to read a CSV whose merchant field contains quoted commas?
   A. Python's csv module (or DuckDB) B. `cut -d,` C. `awk -F,` D. `tr ',' '\t'`
10. `awk -F, '{ t[$7] += $6 } END { for (c in t) print c, t[c] }' f` prints currencies in a different order each time. Fix?
   A. add `-v sort=1` B. use `$7` instead of `c` C. pipe the output to `sort` D. use `printf`
