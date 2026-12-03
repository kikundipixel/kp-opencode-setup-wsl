#!/usr/bin/env bash
# free-model-watch.sh — answer, without a human: is every $0 seat in
# model-policy.env still routable here and still $0? And: what free ids exist
# that we did not know about?
#
# Design record: ~/.config/opencode/docs/free-model-watch.md
#
# Modes
#   --check   (default) every id the policy names: routable? free?   [watchdog]
#   --scan            the whole catalog vs the state file: new / gone [scout]
#   --daily           --check and --scan, one network fetch           [timer]
#
# Which ids must be $0 is not guessed: it is declared in the policy as
#   FREE_SEATS=FREE_MODEL,STRONG_MODEL,DISPATCH_MODEL
# Every other id the policy names (HARNESS, IMPLEMENT, FALLBACK) is expected to
# be paid. Reporting those as "no longer free" would alert every single day and
# train you to ignore the job.
#
# Exit
#   0 all good                    1 a $0 seat is no longer free
#   2 could not check             3 dead id (catalogued, not routable)
#   4 unknown id (in neither) — a typo, not a removal
#   Precedence: 3 > 4 > 1 > 2 > 0. Paid-by-design ids never fail the run.
#
# It NEVER writes model-policy.env or an agent pin. It prints the fix instead.
#
# Overrides (tests): MODEL_POLICY, WATCH_STATE_DIR, WATCH_CATALOG_URL, WATCH_NO_NOTIFY=1
set -euo pipefail
exec python3 - "$@" <<'PY'
import json, os, subprocess, sys, urllib.request
from datetime import datetime, timezone
from pathlib import Path

BASE = Path(os.environ.get("OPENCODE_BASE") or Path.home() / ".config" / "opencode")
POLICY = Path(os.environ.get("MODEL_POLICY") or BASE / "model-policy.env")
STATE_DIR = Path(os.environ.get("WATCH_STATE_DIR") or BASE / "state")
STATE = STATE_DIR / "free-models.tsv"
NOTIFIED = STATE_DIR / "policy-notified.tsv"
STATUS = STATE_DIR / "free-model-watch.status"
LOG = STATE_DIR / "free-model-watch.log"
BLIND = STATE_DIR / "free-model-watch.blind-days"
CATALOG_URL = os.environ.get("WATCH_CATALOG_URL") or "https://models.dev/api.json?type=all"
NO_NOTIFY = os.environ.get("WATCH_NO_NOTIFY") == "1"

ARGS = sys.argv[1:]
if "--help" in ARGS or "-h" in ARGS:
    print("usage: free-model-watch.sh [--check|--scan|--daily] [--no-notify]\n"
          "  --check  ids named by model-policy.env: routable? free?  (default)\n"
          "  --scan   whole catalog vs state: new / no-longer-free / gone\n"
          "  --daily  both, one network fetch (what the timer runs)\n"
          "exit: 0 ok, 1 a $0 seat is paid, 2 could not check, 3 dead id, 4 unknown id")
    raise SystemExit(0)
MODES = [a for a in ARGS if a in ("--check", "--scan", "--daily")]
MODE = MODES[-1] if MODES else "--check"
if "--no-notify" in ARGS:
    NO_NOTIFY = True

RANK = {"ok": 0, "uncatalogued": 1, "blind": 2, "paid": 3, "unknown": 4, "dead": 5}
EXIT = {"dead": 3, "unknown": 4, "paid": 1, "blind": 2}
DEFAULT_SEATS = "FREE_MODEL,STRONG_MODEL,DISPATCH_MODEL"


def now_iso():
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def today():
    return datetime.now(timezone.utc).date().isoformat()


def log(msg):
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    with LOG.open("a") as f:
        f.write(f"{now_iso()} {msg}\n")
    try:
        keep = LOG.read_text().splitlines()[-500:]
        LOG.write_text("\n".join(keep) + "\n")
    except Exception:
        pass


def notify(title, body, urgency="normal"):
    if NO_NOTIFY:
        log(f"NOTIFY-SUPPRESSED [{title}] {body}")
        return
    try:
        subprocess.run(["notify-send", "-a", "free-model-watch", "-u", urgency,
                        title, body], check=False, timeout=15)
    except Exception as e:
        log(f"notify-send failed: {e}")
    log(f"NOTIFY [{title}] {body}")


def parse_policy(path):
    """Every KEY=value in the policy file; ids are the values with a '/'."""
    out = {}
    if not path.exists():
        return out
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        k, v = k.strip(), v.strip().strip('"').strip("'")
        if k:
            out[k] = v
    return out


def fetch_catalog():
    try:
        # models.dev answers 403 to urllib's default user-agent; curl is fine.
        req = urllib.request.Request(CATALOG_URL, headers={
            "User-Agent": "free-model-watch/1.0 (curl-compatible)",
            "Accept": "application/json",
        })
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.load(r), None
    except Exception as e:
        return None, f"{type(e).__name__}: {e}"


def fetch_router():
    try:
        out = subprocess.run(["opencode", "models"], capture_output=True,
                             text=True, timeout=180)
        if out.returncode != 0:
            return None, f"'opencode models' exited {out.returncode}"
        return {l.strip() for l in out.stdout.splitlines() if l.strip()}, None
    except FileNotFoundError:
        return None, "opencode not on PATH"
    except Exception as e:
        return None, f"{type(e).__name__}: {e}"


def cost_of(cat, rid):
    prov, _, model = rid.partition("/")
    entry = ((cat.get(prov) or {}).get("models") or {}).get(model)
    if entry is None:
        return None
    c = entry.get("cost") or {}
    return {k: (c.get(k) or 0) for k in ("input", "output", "cache_read")}


def classify(rid, cat, router):
    prov, _, model = rid.partition("/")
    listed = model in ((cat.get(prov) or {}).get("models") or {})
    routable = rid in router
    if listed and routable:
        c = cost_of(cat, rid)
        return ("ok" if all(v == 0 for v in c.values()) else "paid"), c
    if listed:
        return "dead", None
    if routable:
        return "uncatalogued", None
    return "unknown", None


def read_tsv(path):
    rows = {}
    if path.exists():
        for line in path.read_text().splitlines():
            if not line or line.startswith("#"):
                continue
            p = line.split("\t")
            if len(p) >= 5:
                rows[p[0]] = p[1:5]
    return rows


def read_notified():
    out = {}
    if NOTIFIED.exists():
        for line in NOTIFIED.read_text().splitlines():
            if not line or line.startswith("#"):
                continue
            p = line.split("\t")
            if len(p) >= 2:
                out[p[0]] = p[1]
    return out


def atomic_write(path, text):
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text)
    os.replace(tmp, path)


def write_tsv(rows):
    out = ["# id\tfirst_seen\tlast_seen\tlast_state\tlast_notified"]
    for rid in sorted(rows):
        out.append("\t".join([rid] + rows[rid]))
    atomic_write(STATE, "\n".join(out) + "\n")


def write_notified(seen):
    out = ["# id\tlast_notified_status"]
    for rid in sorted(seen):
        out.append(f"{rid}\t{seen[rid]}")
    atomic_write(NOTIFIED, "\n".join(out) + "\n")


def write_status(worst, detail):
    atomic_write(STATUS, f"ts={now_iso()} worst={worst} detail={detail or '-'}\n")


def bump_blind(failed):
    days = 0
    try:
        if BLIND.exists():
            days = int(BLIND.read_text().strip() or 0)
    except Exception:
        days = 0
    if failed:
        days += 1
        BLIND.write_text(str(days))
    elif days:
        BLIND.write_text("0")
    return days


def group(ids):
    by = {}
    for rid in ids:
        by.setdefault(rid.split("/", 1)[1], []).append(rid)
    out = []
    for name in sorted(by):
        out.append(f"  {name}")
        out.extend(f"    {rid}" for rid in sorted(by[name]))
    return out


def run_check(vars, ids, cat, router):
    fallback = vars.get("FALLBACK_MODEL", "FALLBACK_MODEL")
    raw = vars.get("FREE_SEATS")
    if raw:
        seats = {s for s in raw.replace(",", " ").split() if s}
    else:
        seats = {s for s in DEFAULT_SEATS.split(",")}
        print(f"note: FREE_SEATS not declared; assuming {DEFAULT_SEATS}")
        log(f"FREE_SEATS not declared; assuming {DEFAULT_SEATS}")

    lines, detail, fails, warns = [], [], [], 0
    for key, rid in ids.items():
        st, cost = classify(rid, cat, router)
        fail = st in ("dead", "unknown") or (st == "paid" and key in seats)
        if st == "ok":
            c = cost
            lines.append(f"{key:<15} {rid:<44} in={c['input']} out={c['output']} "
                         f"cache={c['cache_read']}  FREE")
            word = "ok"
        elif st == "paid":
            c = cost
            tail = "NO LONGER FREE" if key in seats else "paid (expected)"
            lines.append(f"{key:<15} {rid:<44} in={c['input']} out={c['output']} "
                         f"cache={c['cache_read']}  {tail}")
            word = "paid" if key in seats else "paid-expected"
            if key in seats:
                lines.append(f"{'':<15} -> set {key} to {fallback} in {POLICY}")
        elif st == "dead":
            lines.append(f"{key:<15} {rid:<44} DEAD — catalogued on models.dev, not routable here")
            word = "dead"
            if rid != fallback:
                lines.append(f"{'':<15} -> set {key} to {fallback} in {POLICY}")
            else:
                lines.append(f"{'':<15} -> the fallback itself is dead; pick a model that routes")
        elif st == "unknown":
            lines.append(f"{key:<15} {rid:<44} UNKNOWN — in neither the catalog nor "
                         f"'opencode models' (typo?)")
            word = "typo"
        else:
            lines.append(f"{key:<15} {rid:<44} routable but absent from models.dev — "
                         f"price unknown")
            word = "warn"
            warns += 1
        detail.append(f"{key}:{word}")
        if fail:
            fails.append((key, rid, st))

    print("\n".join(lines))

    if fails:
        worst = max((f[2] for f in fails), key=lambda s: RANK[s])
    elif warns:
        worst = "uncatalogued"
    else:
        worst = "ok"

    seen = read_notified()
    fresh = []
    for key, rid, st in fails:
        if seen.get(rid) != st:
            fresh.append((key, rid, st))
            seen[rid] = st
    # A recovered id is forgotten here, so a later break alerts again.
    for rid in list(seen):
        if rid in ids.values() and not any(rid == f[1] for f in fails):
            del seen[rid]
    write_notified(seen)

    if fresh and WORST_IS_ALERT(worst):
        body = "; ".join(f"{k}={v}" for k, v, _ in fresh)
        title = {"dead": "free-model-watch: dead model id",
                 "unknown": "free-model-watch: unknown model id",
                 "paid": "free-model-watch: no longer free"}[worst]
        notify(title, f"{body} — revert to {fallback} in model-policy.env", "critical")

    log(f"check worst={worst} " + " ".join(detail))
    write_status(worst, ",".join(detail))
    return EXIT.get(worst, 0)


def WORST_IS_ALERT(worst):
    return worst in ("dead", "unknown", "paid")


def run_scan(policy, cat, router, publish_status=True):
    rows = read_tsv(STATE)
    free_ids, paid_ids = set(), set()
    for rid in router:
        c = cost_of(cat, rid)
        if c is None:
            continue
        (free_ids if all(v == 0 for v in c.values()) else paid_ids).add(rid)

    new_free = [i for i in sorted(free_ids) if i not in rows]
    newly_paid = [i for i in sorted(free_ids | paid_ids)
                  if i in rows and rows[i][2] == "free" and i in paid_ids]
    gone = [i for i in sorted(rows) if i not in router and rows[i][2] != "gone"]

    print(f"routable: {len(router)}   free: {len(free_ids)}   paid: {len(paid_ids)}")
    if new_free:
        print("NEW free id(s):")
        print("\n".join(group(new_free)))
    if newly_paid:
        print("NO LONGER FREE:")
        print("\n".join(group(newly_paid)))
    if gone:
        print("GONE from the router:")
        print("\n".join(group(gone)))
    if not (new_free or newly_paid or gone):
        print("no change")

    alerted = []
    for rid in gone:
        if rows[rid][3] != "removed":
            alerted.append(f"{rid} (gone)")
            rows[rid][3] = "removed"
    for rid in newly_paid:
        if rows[rid][3] != "no-longer-free":
            alerted.append(f"{rid} (no longer free)")
            rows[rid][3] = "no-longer-free"

    for rid in free_ids | paid_ids:
        prev = rows.get(rid)
        rows[rid] = [prev[0] if prev else today(), today(),
                     "free" if rid in free_ids else "paid",
                     prev[3] if prev else ""]
    for rid in gone:
        rows[rid][1] = today()
        rows[rid][2] = "gone"

    write_tsv(rows)
    if alerted:
        notify("free-model-watch: catalog changed", "; ".join(alerted[:8]), "normal")

    worst = "warn" if alerted else ("info" if new_free else "ok")
    log(f"scan new={len(new_free)} newly_paid={len(newly_paid)} gone={len(gone)}")
    if publish_status:
        write_status(worst, f"new={len(new_free)},no_longer_free={len(newly_paid)},"
                            f"gone={len(gone)}")
    return 0


def main():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    vars = parse_policy(POLICY)
    ids = {k: v for k, v in vars.items() if "/" in v}
    if not ids:
        print(f"no model ids found in {POLICY}", file=sys.stderr)
        return 2

    cat, cat_err = fetch_catalog()
    router, router_err = fetch_router()

    if cat is None or router is None:
        err = cat_err or router_err
        days = bump_blind(True)
        print(f"could not check: {err}", file=sys.stderr)
        log(f"blind day {days}: {err}")
        write_status("blind", f"error={err}".replace(" ", "_"))
        if days >= 3 and (days - 3) % 7 == 0:      # day 3, then weekly
            notify("free-model-watch: monitor is blind",
                   f"{days} days without a successful check ({err}). "
                   f"This is the monitor failing, not a model.", "normal")
        return 2
    bump_blind(False)

    if MODE == "--scan":
        return run_scan(vars, cat, router)
    if MODE == "--daily":
        run_scan(vars, cat, router, publish_status=False)   # check owns the status
        return run_check(vars, ids, cat, router)
    return run_check(vars, ids, cat, router)


raise SystemExit(main())
PY
