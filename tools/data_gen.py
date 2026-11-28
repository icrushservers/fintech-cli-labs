"""Overnight file drop for Lectures 9 and 10 (Linux command line).

Writes seeded, synthetic files for a card issuer's end-of-day drop:
  drop/<YYYY-MM-DD>/card_txns_<YYYYMMDD>.csv      card transactions (C001-C012 from L8)
  drop/<YYYY-MM-DD>/fix_orders_<YYYYMMDD>.log     FIX 4.4 order flow from the trading desk (SOH-delimited)
  drop/<YYYY-MM-DD>/ach_<YYYYMMDD>.txt            NACHA ACH file (94-char fixed width)
  drop/<YYYY-MM-DD>/cardauth_<YYYYMMDD>.log       card-authorization service log (leaks a few PANs)
  drop/<YYYY-MM-DD>/fx_rates_<YYYYMMDD>.json      FX rates in the Frankfurter API's shape
  drop/<YYYY-MM-DD>/control_<YYYYMMDD>.txt        upstream control totals (for reconciliation in L10)
  drop/<YYYY-MM-DD>/MANIFEST.sha256               checksums written by the sender

Day 1 (2026-12-01) is clean. Day 2 (2026-12-02) has two defects for L10, found one after the other:
  - the ACH file was truncated in transit (checksum no longer matches the manifest);
    the sender's re-send is in resend/2026-12-02/
  - the upstream extract lost one transaction row before the file was written, so the file's
    checksum is fine but its row count and amount total disagree with the control file

Usage: python3 data_gen.py <out_dir>
All card numbers are synthetic test numbers, not real cards.
"""
import datetime as dt
import hashlib
import json
import os
import random
import sys


# ---------------------------------------------------------------- cardholders (same as L8)
def luhn_ok(pan):
    s = 0
    for i, ch in enumerate(reversed(pan)):
        d = int(ch)
        if i % 2 == 1:
            d *= 2
            if d > 9:
                d -= 9
        s += d
    return s % 10 == 0


def make_pan(prefix, rng):
    body = prefix + "".join(str(rng.randint(0, 9)) for _ in range(15 - len(prefix)))
    for check in range(10):
        if luhn_ok(body + str(check)):
            return body + str(check)


CARDHOLDERS_SPEC = [
    ("C001", "Avery Nguyen", "US", 5000), ("C002", "Blake Ortiz", "US", 4000), ("C003", "Casey Patel", "EU", 8000),
    ("C004", "Devon Brooks", "US", 3000), ("C005", "Emerson Lee", "UK", 3500), ("C006", "Finley Shah", "US", 2000),
    ("C007", "Gray Moreno", "EU", 2500), ("C008", "Harper Kim", "US", 6000), ("C009", "Indigo Chen", "UK", 3000),
    ("C010", "Jordan Reyes", "US", 4000), ("C011", "Kai Okafor", "EU", 400), ("C012", "Logan Price", "US", 3000)]


def cardholders(seed=8):
    """Same PANs as Lecture 8's data_gen.build_cardholders (before its seeded defects)."""
    rng = random.Random(seed)
    out = {}
    for cid, name, region, limit in CARDHOLDERS_SPEC:
        pan = make_pan("4000" if region == "US" else ("5100" if region == "EU" else "3700"), rng)
        out[cid] = {"name": name, "region": region, "pan": pan}
    return out


CH = cardholders()
CUR = {"US": "USD", "EU": "EUR", "UK": "GBP"}

MERCHANTS = [  # name, MCC
    ("Whole Foods", "5411"), ("Kroger", "5411"), ("Tesco", "5411"), ("Carrefour", "5411"),
    ("Shell", "5541"), ("Exxon", "5541"), ("BP", "5541"),
    ("Starbucks", "5814"), ("Pret A Manger", "5814"), ("Chipotle", "5814"),
    ("Amazon", "5942"), ("Target", "5310"), ("Walmart", "5310"), ("IKEA", "5712"),
    ("Delta Air Lines", "3058"), ("Uber", "4121"), ("Netflix", "4899"), ("Spotify", "4899"),
    ("Apple Store", "5732"), ("Hilton", "3504"), ("CVS Pharmacy", "5912"), ("Home Depot", "5200")]
MERCHANT_W = [9, 8, 4, 4, 6, 5, 3, 10, 4, 6, 12, 7, 7, 2, 1, 6, 3, 3, 2, 1, 4, 3]
CARD_W = [10, 8, 9, 7, 6, 5, 4, 9, 5, 7, 3, 4]


def write(path, text, mode="w"):
    with open(path, mode, newline="") as f:
        f.write(text)


# ---------------------------------------------------------------- 1. card transactions
def gen_txns(day, rng, n):
    rows = []
    start = dt.datetime.combine(day, dt.time(0, 0))
    secs = sorted(rng.randint(0, 86399) for _ in range(n))
    ids = list(CH.keys())
    for i, s in enumerate(secs):
        cid = rng.choices(ids, CARD_W)[0]
        m, mcc = rng.choices(MERCHANTS, MERCHANT_W)[0]
        amt = round(min(2500.0, rng.lognormvariate(3.4, 0.9)), 2)
        if mcc in ("3058", "3504"):
            amt = round(amt * 6 + 150, 2)
        r = rng.random()
        status = "APPROVED" if r < 0.92 else ("DECLINED" if r < 0.98 else "REVERSED")
        ts = (start + dt.timedelta(seconds=s, milliseconds=rng.randint(0, 999))).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"
        rows.append([f"T{day:%Y%m%d}{i + 1:05d}", ts, cid, m, mcc, f"{amt:.2f}", CUR[CH[cid]["region"]], status])
    return rows


# ---------------------------------------------------------------- 2. FIX order log
SOH = "\x01"
SYMBOLS = {"AAPL": 238.0, "MSFT": 512.0, "JPM": 301.0, "GS": 745.0, "BAC": 51.0, "C": 98.0, "WFC": 84.0, "MS": 152.0,
           "NVDA": 181.0, "V": 352.0}
REJECTS = ["Insufficient buying power", "Price outside collar", "Unknown symbol", "Duplicate ClOrdID"]


def fix_msg(fields, seq, sending_time, sender, target):
    body = [("35", fields[0][1]), ("49", sender), ("56", target), ("34", str(seq)), ("52", sending_time)] + fields[1:]
    body_s = "".join(f"{k}={v}{SOH}" for k, v in body)
    head = f"8=FIX.4.4{SOH}9={len(body_s)}{SOH}"
    cks = sum((head + body_s).encode()) % 256
    return f"{head}{body_s}10={cks:03d}{SOH}"


def gen_fix(day, rng, n_orders):
    """Orders from the desk's OMS (BANKOMS) to a broker (BROKER1). Returns log lines and a truth list."""
    open_ = dt.datetime.combine(day, dt.time(14, 30))  # 09:30 New York (EST, UTC-5) in December
    events = []
    truth = []
    for i in range(n_orders):
        t = open_ + dt.timedelta(seconds=rng.randint(0, 6 * 3600 + 1800 - 120), milliseconds=rng.randint(0, 999))
        sym = rng.choice(list(SYMBOLS))
        side = rng.choice(["1", "2"])
        qty = rng.choice([100, 200, 300, 500, 1000, 1500, 2000])
        px = round(SYMBOLS[sym] * (1 + rng.uniform(-0.01, 0.01)), 2)
        clid = f"ORD{day:%m%d}-{i + 1:04d}"
        oid = f"BRK{rng.randint(10**7, 10**8 - 1)}"
        r = rng.random()
        if r < 0.025:
            sym, reason = "TWTR", "Unknown symbol"   # delisted ticker still in a trader's watchlist
            px = 53.70
        events.append((t, "OUT", [("35", "D"), ("11", clid), ("55", sym), ("54", side), ("38", str(qty)), ("40", "2"),
                                  ("44", f"{px:.2f}"), ("59", "0"), ("60", t.strftime("%Y%m%d-%H:%M:%S.%f")[:-3])]))
        if r < 0.09:
            if r >= 0.025:
                reason = rng.choice(REJECTS[:2] + REJECTS[3:])
            te = t + dt.timedelta(milliseconds=rng.randint(3, 40))
            events.append((te, "IN", [("35", "8"), ("37", "NONE"), ("11", clid), ("17", f"E{clid}-R"), ("150", "8"), ("39", "8"),
                                      ("55", sym), ("54", side), ("38", str(qty)), ("14", "0"), ("151", "0"), ("6", "0"),
                                      ("58", reason)]))
            truth.append({"clid": clid, "sym": sym, "status": "REJECTED", "reason": reason, "fills": []})
            continue
        te = t + dt.timedelta(milliseconds=rng.randint(2, 30))
        events.append((te, "IN", [("35", "8"), ("37", oid), ("11", clid), ("17", f"E{clid}-0"), ("150", "0"), ("39", "0"),
                                  ("55", sym), ("54", side), ("38", str(qty)), ("44", f"{px:.2f}"), ("14", "0"), ("151", str(qty)), ("6", "0")]))
        nfill = rng.choice([1, 1, 1, 2, 2, 3]) if r < 0.93 else 0  # ~7% never fill (rest on the book)
        left, cum, notional, fills = qty, 0, 0.0, []
        for k in range(nfill):
            last = left if k == nfill - 1 else rng.choice([q for q in (100, 200, 300, 500) if q < left] or [left])
            lpx = round(px - rng.choice([0, 0.01, 0.02]) if side == "1" else px + rng.choice([0, 0.01, 0.02]), 2)
            left -= last; cum += last; notional += last * lpx
            te = te + dt.timedelta(seconds=rng.randint(1, 240), milliseconds=rng.randint(0, 999))
            status = "2" if left == 0 else "1"
            events.append((te, "IN", [("35", "8"), ("37", oid), ("11", clid), ("17", f"E{clid}-{k + 1}"), ("150", "F"), ("39", status),
                                      ("55", sym), ("54", side), ("38", str(qty)), ("44", f"{px:.2f}"), ("31", f"{lpx:.2f}"),
                                      ("32", str(last)), ("14", str(cum)), ("151", str(left)), ("6", f"{notional / cum:.4f}")]))
            fills.append((last, lpx))
        truth.append({"clid": clid, "sym": sym, "side": side, "status": "FILLED" if nfill else "OPEN", "fills": fills})
    events.sort(key=lambda e: e[0])
    lines, seq = [], {"OUT": 0, "IN": 0}
    for t, d, f in events:
        seq[d] += 1
        stime = t.strftime("%Y%m%d-%H:%M:%S.%f")[:-3]
        snd, tgt = ("BANKOMS", "BROKER1") if d == "OUT" else ("BROKER1", "BANKOMS")
        lines.append(f"{t:%Y-%m-%d %H:%M:%S}.{t.microsecond // 1000:03d} {d:<3} " + fix_msg(f, seq[d], stime, snd, tgt))
    return lines, truth


# ---------------------------------------------------------------- 3. NACHA ACH file
FIRST = ["Maria", "James", "Wei", "Aisha", "Carlos", "Olivia", "Noah", "Priya", "Liam", "Sofia", "Mateo", "Emma", "Ethan",
         "Fatima", "Lucas", "Mia", "Daniel", "Grace", "Omar", "Chloe", "Ryan", "Zoe", "Hiro", "Ava"]
LAST = ["Garcia", "Smith", "Zhang", "Khan", "Lopez", "Johnson", "Brown", "Iyer", "Davis", "Rossi", "Hernandez", "Wilson",
        "Taylor", "Ali", "Martin", "Nguyen", "Clark", "Lewis", "Hassan", "Walker", "Young", "King", "Sato", "Scott"]


def routing(rng):
    d = [rng.randint(0, 9) for _ in range(8)]
    d[0] = rng.choice([0, 1, 2, 3])  # Federal Reserve routing symbol ranges
    w = [3, 7, 1, 3, 7, 1, 3, 7]
    chk = (10 - sum(a * b for a, b in zip(d, w)) % 10) % 10
    return "".join(map(str, d)), str(chk)


def rec(*parts):
    s = "".join(parts)
    assert len(s) == 94, (len(s), s)
    return s


def gen_ach(day, rng, n_credit, n_debit):
    ymd = day.strftime("%y%m%d")
    eff = (day + dt.timedelta(days=1)).strftime("%y%m%d")
    odfi8, odfi_chk = "11100061", ""
    lines = [rec("1", "01", " 111000614", "1987654321", ymd, "0230", "A", "094", "10", "1",
                 f"{'FEDERAL RESERVE BANK':<23}", f"{'LONE STAR CARD BANK':<23}", f"{'':<8}")]
    batches = [("220", "PPD", "PAYROLL", "Lone Star Payroll", "1234567890", n_credit, "22"),
               ("225", "PPD", "LOAN PMT", "Lone Star Card Bank", "9876543210", n_debit, "27")]
    entries_total, hash_total, deb_total, cred_total = 0, 0, 0, 0
    truth = []
    trace = 0
    for b_no, (svc, sec, desc, comp, cid, n, tcode) in enumerate(batches, start=1):
        lines.append(rec("5", svc, f"{comp.upper()[:16]:<16}", f"{'':<20}", cid, sec, f"{desc:<10}", ymd, eff, "   ", "1",
                         odfi8, f"{b_no:07d}"))
        b_hash, b_deb, b_cred = 0, 0, 0
        for _ in range(n):
            trace += 1
            r8, chk = routing(rng)
            acct = str(rng.randint(10**7, 10**12 - 1))
            if tcode == "22":
                cents = rng.randint(120000, 680000)
            else:
                cents = rng.randint(15000, 95000)
            name = f"{rng.choice(FIRST)} {rng.choice(LAST)}".upper()
            ind = f"EMP{rng.randint(10000, 99999)}" if tcode == "22" else f"LN{rng.randint(100000, 999999)}"
            lines.append(rec("6", tcode, r8, chk, f"{acct:<17}", f"{cents:010d}", f"{ind:<15}", f"{name[:22]:<22}", "  ", "0",
                             odfi8, f"{trace:07d}"))
            b_hash += int(r8)
            if tcode == "22":
                b_cred += cents
            else:
                b_deb += cents
            truth.append({"batch": b_no, "code": tcode, "cents": cents, "name": name})
        lines.append(rec("8", svc, f"{n:06d}", f"{b_hash % 10**10:010d}", f"{b_deb:012d}", f"{b_cred:012d}", cid,
                         f"{'':<19}", f"{'':<6}", odfi8, f"{b_no:07d}"))
        entries_total += n; hash_total += b_hash; deb_total += b_deb; cred_total += b_cred
    n_records = len(lines) + 1
    blocks = (n_records + 9) // 10
    lines.append(rec("9", f"{len(batches):06d}", f"{blocks:06d}", f"{entries_total:08d}", f"{hash_total % 10**10:010d}",
                     f"{deb_total:012d}", f"{cred_total:012d}", f"{'':<39}"))
    while len(lines) % 10:
        lines.append("9" * 94)
    return lines, truth, deb_total, cred_total


# ---------------------------------------------------------------- 4. card-authorization service log
def gen_applog(day, rng, txns, leak_cards, fake_ref):
    start = dt.datetime.combine(day, dt.time(0, 0))
    out = []
    for t in txns:
        ts = dt.datetime.strptime(t[1], "%Y-%m-%dT%H:%M:%S.%fZ")
        req = "%06x" % rng.randint(0, 16**6 - 1)
        lat = int(rng.lognormvariate(4.3, 0.35))
        incident = ts.hour == 13 and 10 <= ts.minute < 40
        if incident:
            lat = rng.randint(1800, 3000)
        res = t[7] if t[7] != "REVERSED" else "APPROVED"
        out.append((ts, "INFO", f"auth-svc [req={req}] auth card={t[2]} mcc={t[4]} amount={t[5]} cur={t[6]} result={res} latency_ms={lat}"))
        if lat > 1000:
            out.append((ts + dt.timedelta(milliseconds=lat), "WARN", f"auth-svc [req={req}] slow issuer response latency_ms={lat}"))
        if incident and rng.random() < 0.5:
            out.append((ts + dt.timedelta(milliseconds=3000), "ERROR", f"auth-svc [req={req}] issuer timeout card={t[2]} after_ms=3000"))
    # a few unrelated errors on other hours (database blips)
    for h, m in ((4, 17), (9, 41), (19, 3)):
        out.append((start + dt.timedelta(hours=h, minutes=m, seconds=rng.randint(0, 59)), "ERROR",
                    "auth-svc ledger-db connection reset; retrying in 500 ms"))
    # heartbeat every 5 minutes
    for k in range(0, 86400, 300):
        out.append((start + dt.timedelta(seconds=k), "INFO", "auth-svc health ok"))
    # leaked PANs in debug lines (a developer left payload logging on), plus one 16-digit order reference
    for i, cid in enumerate(leak_cards):
        ts = start + dt.timedelta(hours=2 + i * 4, minutes=rng.randint(0, 59), seconds=rng.randint(0, 59))
        out.append((ts, "DEBUG", f'auth-svc [req={"%06x" % rng.randint(0, 16**6 - 1)}] request payload={{"card":"{cid}","pan":"{CH[cid]["pan"]}","amt":"{rng.randint(5, 90)}.00"}}'))
    ts = start + dt.timedelta(hours=17, minutes=12, seconds=5)
    out.append((ts, "DEBUG", f'auth-svc [req=0a1b2c] settlement batch order_ref={fake_ref} accepted'))
    out.sort(key=lambda e: e[0])
    return [f"{t:%Y-%m-%dT%H:%M:%S}.{t.microsecond // 1000:03d}Z {lvl:<5} {msg}" for t, lvl, msg in out]


def fake_ref(rng):
    while True:
        s = "".join(str(rng.randint(0, 9)) for _ in range(16))
        if s[0] in "123456789" and not luhn_ok(s):
            return s


# ---------------------------------------------------------------- main
def build_day(out, day, seed, defects=False):
    rng = random.Random(seed)
    d = os.path.join(out, "drop", day.isoformat())
    os.makedirs(d, exist_ok=True)
    ymd = day.strftime("%Y%m%d")
    files = {}

    txns = gen_txns(day, rng, 2400 if not defects else 2350)
    header = "txn_id,ts_utc,card_id,merchant,mcc,amount,currency,status"
    full_txns = list(txns)
    sent_txns = txns
    if defects:
        sent_txns = txns[:1199] + txns[1200:]  # one row lost between extract and transfer
    files["card_txns"] = f"card_txns_{ymd}.csv"
    write(os.path.join(d, files["card_txns"]), header + "\n" + "\n".join(",".join(r) for r in sent_txns) + "\n")

    fix_lines, fix_truth = gen_fix(day, rng, 160)
    files["fix"] = f"fix_orders_{ymd}.log"
    write(os.path.join(d, files["fix"]), "\n".join(fix_lines) + "\n")

    ach_lines, ach_truth, deb, cred = gen_ach(day, rng, 40, 15)
    files["ach"] = f"ach_{ymd}.txt"
    ach_text = "\n".join(ach_lines) + "\n"

    leak = ["C001", "C003", "C008", "C005"] if not defects else ["C002"]
    app = gen_applog(day, rng, txns, leak, fake_ref(rng))
    files["applog"] = f"cardauth_{ymd}.log"
    write(os.path.join(d, files["applog"]), "\n".join(app) + "\n")

    rates = {"USD": 1.0, "EUR": 0.9432, "GBP": 0.7861} if not defects else {"USD": 1.0, "EUR": 0.9418, "GBP": 0.7855}
    fx = {"amount": 1.0, "base": "USD", "date": day.isoformat(),
          "rates": {"EUR": rates["EUR"], "GBP": rates["GBP"], "JPY": 151.27, "CAD": 1.3954, "CHF": 0.8815, "MXN": 18.412}}
    files["fx"] = f"fx_rates_{ymd}.json"
    write(os.path.join(d, files["fx"]), json.dumps(fx, indent=2) + "\n")

    # control totals computed by the sender BEFORE transfer (so day 2's lost row shows up)
    tot = sum(int(r[5].replace(".", "")) for r in full_txns)
    control = [
        f"business_date={day.isoformat()}",
        f"card_txns_rows={len(full_txns)}",
        f"card_txns_amount_cents={tot}",
        f"fix_messages={len(fix_lines)}",
        f"ach_entries={len(ach_truth)}",
        f"ach_debit_cents={deb}",
        f"ach_credit_cents={cred}",
    ]
    files["control"] = f"control_{ymd}.txt"
    write(os.path.join(d, files["control"]), "\n".join(control) + "\n")

    # manifest: sender checksums of what they sent (ACH checksum taken before truncation)
    def sha(text):
        return hashlib.sha256(text.encode()).hexdigest()
    man = []
    for key in ("card_txns", "fix", "ach", "applog", "fx", "control"):
        p = os.path.join(d, files[key])
        if key == "ach":
            man.append(f"{sha(ach_text)}  {files[key]}")
        else:
            with open(p, "rb") as f:
                man.append(f"{hashlib.sha256(f.read()).hexdigest()}  {files[key]}")
    if defects:
        # the full ACH file is what the sender re-sends after the incident call
        os.makedirs(os.path.join(out, "resend", day.isoformat()), exist_ok=True)
        write(os.path.join(out, "resend", day.isoformat(), files["ach"]), ach_text)
        ach_text = "\n".join(ach_lines[:-3]) + "\n"   # truncated in transit
    write(os.path.join(d, files["ach"]), ach_text)
    write(os.path.join(d, "MANIFEST.sha256"), "\n".join(man) + "\n")
    return {"dir": d, "files": files, "txns": sent_txns, "fix": fix_truth, "ach": ach_truth, "deb": deb, "cred": cred}


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    build_day(out, dt.date(2026, 12, 1), 901)
    build_day(out, dt.date(2026, 12, 2), 902, defects=True)
    print("wrote", os.path.join(out, "drop"))
