# Lab 9: What landed overnight?

You started this week as a data engineer at the card issuer from Lectures 6–8. Overnight, upstream
systems dropped four files on the server in `drop/2026-12-01/`. Before the 8:00 stand-up, the business
has questions. Answer each one with a pipeline: no spreadsheets, no Python.

**Pairs, about 40 minutes.** T1–T6 are the lab; S1–S3 are stretch.

## How it works
- Each task has a file `lab09/answers/tN.sh`. Write your command(s) below the comments.
- Your commands run **inside** `drop/2026-12-01`, so use plain file names.
- Check one task: `./lab09/check.sh t2`. Check all: `./lab09/check.sh`.
- The checker trims spaces, so `uniq -c` padding is fine. **Line order matters.**
- Try things at the prompt first: `cd drop/2026-12-01`, then build the pipeline one `|` at a time.

## Look before you count (5 minutes, not graded)
```
cd drop/2026-12-01
ls -lh
file *
head -3 card_txns_20261201.csv
head -2 fix_orders_20261201.log | cat -A | cut -c1-120      # ^A is the SOH separator
head -3 ach_20261201.txt
tail -f cardauth_20261201.log        # Ctrl-C to stop
```

## Tasks
| Task | Question | Tools you'll likely need |
|---|---|---|
| T1 | How many transactions? How many distinct cards? | `tail -n +2`, `wc -l`, `cut`, `sort -u` |
| T2 | Top 5 merchants by approved transactions | `grep`, `cut`, `sort`, `uniq -c`, `head` |
| T3 | Approved amount per currency | `awk` with an array |
| T4 | Rejected orders by reason, from the FIX log | `tr '\001' '\|'`, `grep -o`, `uniq -c` |
| T5 | ACH entries per transaction code: count and dollars | `grep '^6'`, `cut -c`, `awk` |
| T6 | Which log lines leak a card number? | `grep -noE`, Luhn check in `awk` |
| S1 | Errors per UTC hour; the first error in Dallas time | `cut -c`, `uniq -c`, `TZ=... date -d` |
| S2 | Filled shares and notional per symbol | `awk` splitting `tag=value` pairs |
| S3 | Approved spend in USD | `jq`, `awk -v` |

The exact output format for each task is in the comments of its answer file.

## Things that will bite you
- The CSV has a **header**. The ACH file has **no** separators: positions are 1-based in `cut -c`.
- `uniq` only merges **adjacent** lines: `sort` first.
- `sort -rn` sorts numbers; plain `sort` sorts text (so `9` > `10`).
- `grep APPROVED` also matches a merchant called "APPROVED Foods". Anchor it: `',APPROVED$'`.
- A 16-digit number isn't always a card number. That's what the Luhn check is for.
- The log is in **UTC**. Dallas is UTC−6 in December. The first error may be on the previous day locally.

## Reading
- Shotts, *The Linux Command Line* (free at linuxcommand.org): ch. 1–4, 6, 17, 19–20.
- Janssens, *Data Science at the Command Line*, 2nd ed. (free online): ch. 2 and 5.
