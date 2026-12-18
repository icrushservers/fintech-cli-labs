# Lab 10: Ship the EOD file

Yesterday's one-liners answered questions. Today they become a job that runs at 06:40 every weekday,
without you. It checks the drop arrived intact, reconciles it with the sender's control totals, masks
card numbers, and packages an encrypted summary for the partner bank. When something's wrong, it must
**stop, say why, and exit with a code a scheduler understands**.

**Pairs, about 40 minutes.** Work in `lab10/eod_recon.sh`; the TODOs are numbered by task.

## The contract
```
./lab10/eod_recon.sh 2026-12-01            # run from the repository root
```
| Exit | Meaning |
|---|---|
| 0 | Published `outbound/<date>/` |
| 2 | Bad usage, or no drop for that date |
| 3 | A file doesn't match `MANIFEST.sha256` |
| 4 | Counts or totals don't match `control_<ymd>.txt` |
| 5 | Another run is already going |

Output in `outbound/<date>/`: `eod_summary_<ymd>.csv.gpg`, `cardauth_<ymd>.masked.log.gz` and `SHA256SUMS`.
Log in `logs/eod_recon_<date>.log`: one timestamped line per step.

Check with `./lab10/check.sh t3` (one task) or `./lab10/check.sh` (all). The checker runs your script on a
scratch copy, so your own `outbound/` and `logs/` aren't touched.

## Tasks
| Task | Do this | Time |
|---|---|---|
| T1 | Lock down the drop: every directory under `drop/` and `resend/` 700, every file 400. Use `find ... -exec chmod`. | 5 min |
| T2 | Strict mode (`set -euo pipefail`) and argument checking → exit 2 with a usage message on stderr. | 6 min |
| T3 | Verify checksums (exit 3), then reconcile five control totals (exit 4). | 10 min |
| T4 | Build the summary, mask the log, encrypt for the partner bank, write `SHA256SUMS`, publish atomically. | 10 min |
| T5 | `umask 077` plus explicit `chmod` on what you create (a default ACL overrides umask, and your Codespace's repository folder has one), an EXIT `trap` that cleans up and logs the outcome, and a `flock` so only one run happens at a time. | 6 min |
| T6 | Write the crontab line in `lab10/crontab.txt`. Install it with `crontab lab10/crontab.txt`. | 3 min |

## The 2 December incident (do this after T3)
```
./lab10/eod_recon.sh 2026-12-02 ; echo "exit $?"     # 3: the ACH file was cut short in transit
cp -f resend/2026-12-02/ach_20261202.txt drop/2026-12-02/
./lab10/eod_recon.sh 2026-12-02 ; echo "exit $?"     # 4: and now?
```
Read your log. What would you tell the sender? (Hint: compare the amount difference to the transactions.)
Why did you need `cp -f`?

## Optional: hand it over
SFTP to the local "partner bank" account (set up by the container):
```
sftp -b - partner@localhost <<< $'cd inbound\nput outbound/2026-12-01/*\nls -l'
```
Databricks: first create a personal access token in your Free Edition workspace (profile icon → **Settings** →
**Developer** → **Access tokens** → **Manage** → **Generate new token**; scope type **Other APIs**, add `files`, then
change its access level from **Read** to **Full access**; lifetime 7 days). Then sign in once, pasting the token at
the hidden prompt: `databricks configure --host https://<your workspace>.cloud.databricks.com`.
(`databricks auth login` doesn't work in a browser-based Codespace: its sign-in redirects to your laptop.)
```
databricks fs cp outbound/2026-12-01/SHA256SUMS dbfs:/Volumes/workspace/default/landing/
databricks fs ls dbfs:/Volumes/workspace/default/landing/
```

## Things that will bite you
- `set -e` doesn't stop on a failure inside `if`, `&&` or `||`. That's how you handle errors on purpose.
- Quote every variable: `"$src"`, not `$src`.
- In a crontab, `%` means "new line". Write `\%`.
- cron runs with almost no environment: no `PATH` additions, no aliases, and a different working directory.
- `gpg` asks questions unless you pass `--batch`. A scheduled job can't answer them.

## Reading
- Shotts, *The Linux Command Line*: ch. 9–11 (permissions, processes, environment), 16 (ssh, sftp), 24, 27, 30, 32 (scripts).
- `man bash` (sections on `set`, `trap`), `man flock`, `man 5 crontab`.
