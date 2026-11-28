# FTEC Data Engineering: command-line, container and Kubernetes labs (Lectures 9–12)

Every student gets the same Linux (Ubuntu 24.04, GNU tools, Dallas time zone) in a browser.

## Get started
1. On GitHub, open this repository → **Code** → **Codespaces** → **Create codespace on main**.
   Local setup on Windows or macOS (Docker Desktop + VS Code Dev Containers): see **[SETUP.md](SETUP.md)**.
2. Wait for the terminal to print `Ready.`
3. Lecture 9: `cat lab09/README.md`. Lecture 10: `cat lab10/README.md`.
   Lecture 11: `cat lab11/README.md`. Lecture 12: `cat lab12/README.md`.

Mac or Windows without the container? Mac ships BSD `sed`, `date` and `awk`; some lab commands behave
differently there. Windows users can use WSL2 (Ubuntu). The container is the supported setup.

## What's here
| Path | What |
|---|---|
| `drop/2026-12-01/` | The overnight drop for 1 Dec 2026 (clean) |
| `drop/2026-12-02/` | The drop for 2 Dec 2026 (two problems, for Lab 10) |
| `resend/2026-12-02/` | What the sender re-sends after the incident call |
| `lab09/` | Lab 9: answer business questions with one-liners |
| `lab10/` | Lab 10: turn them into a scheduled, secure job |
| `lab11/` | Lab 11: package the job and an FX-rates service as containers |
| `lab12/` | Lab 12: run them on a Kubernetes cluster (minikube) |
| `tools/data_gen.py` | Regenerates the drop (seeded, synthetic) |

## The files in a drop
| File | What it is |
|---|---|
| `card_txns_YYYYMMDD.csv` | Card transactions, comma-separated, one header line |
| `fix_orders_YYYYMMDD.log` | Trading desk order flow, FIX 4.4; fields separated by SOH (byte 0x01) |
| `ach_YYYYMMDD.txt` | NACHA ACH file: fixed width, 94 characters per line |
| `cardauth_YYYYMMDD.log` | Card-authorization service log |
| `fx_rates_YYYYMMDD.json` | FX rates (units per 1 USD) |
| `control_YYYYMMDD.txt` | The sender's control totals |
| `MANIFEST.sha256` | The sender's checksums |

All card numbers, names, routing and account numbers are synthetic. The GPG private key in
`lab10/.checker/` exists only so the checker can decrypt your output. Never ship a real private key.
