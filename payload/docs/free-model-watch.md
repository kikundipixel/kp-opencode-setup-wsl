# Free-model watch — spec

**Status:** implemented 2026-10-27. A1–A10 pass on this machine; the timer is enabled.
**Date:** 2026-10-27
**Contains:** the new watch job, plus fixes C2 and C3 from the model-policy verification.

Written against today's facts: `opencode models` lists **189** ids, **10** of them `-free`,
across **9** unique bare names (`beam-free` is routable as both `opencode/beam-free` and
`opencode-go/beam-free`). **34** of the 189 cost $0 — the extra 24 are nvidia
embedding/vision/rerank models, so "free" is not the same as "usable as a seat". `models.dev` is
fetched in one request; no network access is required for the routability half.

## 1. Problem

A dead model id lived in three places at once — `model-policy.env` (`STRONG_MODEL`) and the
`model:` pin of two agent files. Editing the policy alone would have left both agents broken.
It was found by a human running a script, not by anything automatic.

Two things made that possible:

1. **`models.dev` ≠ routable.** The catalog kept listing the removed id at $0, so a price
   check reported it FREE forever. This was a wrong diagnosis in an earlier note (D-5), since
   corrected.
2. **`STRONG_MODEL` had no revert path.** `FREE_MODEL` had `FALLBACK_MODEL`; `beam-free` had
   nothing, and the file's comments still claimed both seats pointed at `FREE_MODEL`.

So the drift is cheap to create and was only caught by hand. That is what this job removes.

## 2. Goals

- **G1** Answer, daily and without a human: is every id this policy names still routable, and
  still $0?
- **G2** Surface the answer where a human or an agent actually looks — not in a log nobody
  opens.
- **G3** Report newly available `-free` ids, so the next free model is found before it is
  needed, not after the current one dies.
- **G4** Never change the policy or an agent pin by itself.

## 3. Non-goals

- Judging whether a $0 model is *good* (`beam-free` was proven to route and to cost $0 — not
  proven to interrogate as well as what it replaced).
- Versioning `~/.config/opencode` under git.
- Replacing `check-model-price.sh`, which stays the human-facing, single-id command.
- Any change to which model any seat uses today.

## 4. Decisions

| # | Decision | Rejected alternative, and why |
|---|---|---|
| D1 | One script, two modes: `--check` (watchdog, default) and `--scan` (catalog scout) | Two scripts: the expensive half — routability × catalog join — is shared |
| D2 | Watch **every id the policy names**, discovered by sourcing the file | Watching `FREE_MODEL` only: `STRONG_MODEL` is the id that actually broke |
| D3 | Identity is the **full `provider/model`**; output groups by bare name | Bare name as identity: one new model on two providers would read as two alerts |
| D4 | Notify **on change only**, plus a status file read by `check-model-alignment.sh` | Log file alone: theatre. In-app session message: costs tokens per run and can drift |
| D5 | Daily, `RandomizedDelaySec=30m`, `Persistent=true`, plus manual | Hourly: catalog churn is not hourly, and every run hits the network |
| D6 | State in `~/.config/opencode/state/free-models.tsv` | `/tmp`: wiped, and the next run re-announces everything |
| D7 | Report and print a paste-ready policy block; **never write** the policy | Auto-edit: a model quietly reassigning its own judge |
| D8 | systemd `--user` timer + plain script | OpenChamber scheduled task: buys a model session for deterministic text. Plain `cron`: wrong on a laptop that sleeps |
| D9 | **One** `FALLBACK_MODEL` for every seat, comments rewritten to say so | A second `STRONG_FALLBACK_MODEL`: a second id that can go stale — the original disease |
| D10 | "New" = id absent from the state file; removals are news too, with higher weight | Additions only: the failure that started this was an id *disappearing* |
| D11 | Check failure is silent until **3 consecutive days**, then alerts as "monitor is blind" | Alerting on the first failure: a laptop offline on a Tuesday teaches you to ignore the job |
| D12 | Script, units, state **and this spec** all under `~/.config/opencode`, the spec in `docs/` | Client repo: a global alert pointing into a project checkout is a link that rots when that checkout moves. Accepted cost: `~/.config/opencode` is untracked, so this document has no history until versioning is decided (§10) |
| D13 | Which ids must be $0 is **declared** (`FREE_SEATS`), never inferred from names or from "every id in the file" | Inferring from the `-free` suffix: an id can be $0 without the name, and `beam-free` is a seat whose key says nothing. Treating every id as a $0 seat: alerts daily about the fallback |

## 5. Components

| File | Role |
|---|---|
| `~/.config/opencode/scripts/free-model-watch.sh` | new — both modes |
| `~/.config/opencode/state/free-models.tsv` | new, runtime — scan ledger: id, first_seen, last_seen, last_state, last_notified |
| `~/.config/opencode/state/policy-notified.tsv` | new, runtime — check-mode dedupe: id, last_notified_status |
| `~/.config/opencode/state/free-model-watch.status` | new, runtime — one line, machine-readable, read by the alignment check |
| `~/.config/opencode/state/free-model-watch.log` | new, runtime — append-only, last 500 lines kept |
| `~/.config/systemd/user/free-model-watch.service` | new — `Type=oneshot`, runs `--daily` |
| `~/.config/systemd/user/free-model-watch.timer` | new — daily, randomised, persistent |
| `~/.config/opencode/model-policy.env` | **C3** — comment repair (§6.2) |
| `~/.config/opencode/check-model-price.sh` | **C2** — message and exit-code honesty (§6.1) |
| `~/.config/opencode/scripts/check-model-alignment.sh` | new check #16 — reads the status file (§7) |
| `~/.config/opencode/AGENTS.md` | pointer to this spec now; the one-line operational rule lands with the build, once A1–A10 pass |
| `~/.config/opencode/docs/free-model-watch.md` | this document |

`--daily` runs `--check` then `--scan`, so one wake-up covers both.

## 6. Behaviour

### 6.1 Exit codes, $0 seats, and the C2 fix

**Which ids must be $0 is declared, not inferred.** `FREE_SEATS` in the policy names the keys
that are cost substitutions (`FREE_MODEL,STRONG_MODEL,DISPATCH_MODEL`); `HARNESS_MODEL`,
`IMPLEMENT_MODEL` and `FALLBACK_MODEL` are *expected* to be paid.

The first run of this script proved why that declaration is needed: without it, it flagged the
fallback as `NO LONGER FREE` and printed *"set HARNESS_MODEL to `opencode-go/deepseek-v4.1-flash`"*
— when that was already its value. A daily alert about the fallback is a daily alert you learn
to ignore. Paid-by-design ids are now reported (`paid (expected)`) and never fail the run.

One catalog fetch, then the join. The catalog is read **first**, because that is what separates
a removed id (`3`) from a typo (`4`):

| Code | Meaning | Emitted when |
|---|---|---|
| 0 | all good | every policy id routable; every $0 seat still $0 |
| 1 | **a $0 seat is paid** | an id in `FREE_SEATS` routes but costs more than 0 |
| 2 | could not check | network, catalog parse, or `opencode` absent |
| 3 | **dead id** | present in the `models.dev` catalog, absent from `opencode models` |
| 4 | **unknown id** | absent from both — a typo rather than a removal |

Precedence when several ids disagree: `3 > 4 > 1 > 2 > 0`.

**C2.** `check-model-price.sh` today prints `listed on models.dev but NOT routable here` while
exiting *before* it queries `models.dev` — the sentence asserts a check it never ran, and a
typo therefore reads as a removed model. Fix: fetch the catalog first, then decide between
`3` and `4`, with distinct messages:

- `3` → `not routable from this install (absent from 'opencode models') — dead id`
- `4` → `unknown id: not in the models.dev catalog either — typo?`
- `2` → `could not check: <reason>` (unchanged meaning, now never used for a bad id)

### 6.2 The C3 fix — one fallback, honest comments

`STRONG_MODEL=opencode-go/beam-free` no longer points at `FREE_MODEL`, but lines 26–32 still
say both seats point at it and that the revert is `FALLBACK_MODEL` when `FREE_MODEL` stops
being free. Replace with an invariant that is true:

```
# The model that is $0 while it lasts. It is one $0 seat among several:
# STRONG_MODEL is another, and it does not point at this id.
FREE_MODEL=opencode/deepseek-v4.1-flash-free

# Which ids must stay $0. Declared, not inferred: HARNESS_MODEL, IMPLEMENT_MODEL
# and FALLBACK_MODEL are expected to be paid, and a watchdog that cries "no
# longer free" about the fallback every day is a watchdog you learn to ignore.
FREE_SEATS=FREE_MODEL,STRONG_MODEL,DISPATCH_MODEL

# The revert for ANY seat whose id stops routing or stops being $0 — FREE_MODEL,
# STRONG_MODEL and DISPATCH_MODEL alike. One fallback for all seats on purpose:
# a second fallback knob would be a second id that can go stale. Set the
# offending key to this value in THIS file; it is the only place to edit.
FALLBACK_MODEL=opencode-go/deepseek-v4.1-flash
```

The rule being encoded is not "`STRONG_MODEL` points at `FREE_MODEL`" — it is **"every $0 seat
has a documented revert, and that revert is `FALLBACK_MODEL`."**

### 6.3 Notification matrix

| Condition | Severity | Notify | Repeat policy |
|---|---|---|---|
| **$0 seat** catalogued, not routable | dead | yes | only on transition *into* dead; forgotten on recovery, so a later break alerts again |
| **any** policy id unknown to both | typo | yes | on transition |
| **$0 seat** routable, cost > 0 | paid | yes | on transition |
| any policy id routable, cost > 0, not a $0 seat | paid (expected) | **no** — printed in the run output only | — |
| free id newly appears | info | **no** — log + status only | — |
| free id disappears from the router | warn | yes | once per id |
| could not check | blind | day **3**, then weekly, worded "monitor is blind, not a model" | counter resets on any success |
| nothing changed | ok | no | — |

Dedupe lives in `last_notified` per id, so a wiped state file causes **one** repeat, never a
permanent loop. Alerts always derive from the current status, never from history.

### 6.4 State and status

`free-models.tsv` — the **scan** ledger, header comment, tab-separated:
`id  first_seen  last_seen  last_state(free|paid|gone)  last_notified`.
`policy-notified.tsv` — the **check** dedupe, `id  last_notified_status`. Separate on purpose:
one shared `last_state` column made the two modes overwrite each other's verdicts, so a dead id
could re-alert every day.
`free-model-watch.status` — one line: `ts=<ISO8601> worst=<ok|info|warn|dead|typo|paid|blind> detail=<key:word,…>`.
All three written atomically (temp file + `mv`) so a killed run cannot leave a half-written state.

### 6.5 Units

```
free-model-watch.service   Type=oneshot, ExecStart=…/free-model-watch.sh --daily
                           Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/%U/bus
free-model-watch.timer     OnCalendar=daily, RandomizedDelaySec=30m, Persistent=true
```

`DBUS_SESSION_BUS_ADDRESS` is set explicitly because `notify-send` needs the user bus and a
`--user` unit does not always inherit it. This machine already has `Linger=yes`, so the timer
fires whether or not you are logged in.

## 7. Integration with the alignment check

`check-model-alignment.sh` gains check #16, which reads the status file:

- `worst=dead|typo|paid` → **FAIL**, naming the offending ids and the revert.
- status file missing or older than 48h → **PASS** with the note `no recent watch status
  (timer may not have run) — run free-model-watch.sh --check`. Covered separately by the blind
  alert; the point is that a dead policy id is the agent's business before it does any work.
- otherwise → PASS.

The script's contract stays `RESULT: aligned` / all PASS, so no consumer changes beyond
`15` → `16`.

## 8. Acceptance

| # | Run | Expect |
|---|---|---|
| A1 | `free-model-watch.sh --check` | exit 0; every policy id `FREE`; status `worst=ok` |
| A2 | `--check` with `MODEL_POLICY=<tmp>` naming `opencode-go/minimax-m3.1-flash-free` | exit 3, "dead id", **exactly one** notification across three consecutive runs |
| A3 | same tmp policy naming `opencode-go/nope-not-real` | exit 4, "typo?" — **not** exit 3 |
| A4 | `--scan` with state file removed | the 10 known ids listed as new; grouped so `beam-free` is one heading, two providers |
| A5 | `--scan` again immediately | silence, exit 0 |
| A6 | `--check` with network forced off | exit 2, **no** notification |
| A7 | state edited to show 2 prior blind days, network still off | exit 2, notification "monitor is blind" |
| A8 | `systemctl --user start free-model-watch.service` | unit — not just the script — runs: `Result=success`, `ExecMainStatus=0`, fresh status line, and `list-timers` shows the next run. **Requires `PATH` in the unit**: systemd's default does not contain `opencode` |
| A9 | `check-model-alignment.sh` after A2 | `RESULT: misaligned`, check #16 FAIL naming the id |
| A10 | `check-model-alignment.sh` on current config | 16 PASS, `RESULT: aligned` |

`--no-notify` exists for A1–A5 so the test run does not spray the desktop.

## 9. Risks

- **Notification may not appear.** If the graphical session's bus differs, `notify-send` is a
  silent no-op. Mitigated by the status file and check #16 — the notification is the fast path,
  not the only path.
- **`models.dev` shape changes.** The join is a single fetch + local filter; a schema change
  fails as exit 2 (blind), never as a false "dead".
- **Untracked scripts.** `free-model-watch.sh` joins `check-model-price.sh` as untracked config
  — no history. Accepted here; versioning `~/.config/opencode` is a separate decision.
- **`beam-free` quality is unproven.** This job proves it routes and costs $0. It does not
  prove the strong seat still interrogates well; if a future grilling feels shallow, suspect
  the pin first.

## 10. Open questions

None blocking. Two deliberately deferred: versioning `~/.config/opencode`; and whether
`check-model-price.sh` should eventually become a thin alias over the new script.

## 11. Approval

Built 2026-10-27 after sign-off on D1–D12, plus **D13**, which the build itself forced (see
below). Delivered: the script, both units, the C3 comment repair + `FREE_SEATS`, the C2
catalog-first rewrite, check #16, and the operational note in the global `AGENTS.md`.

Two defects surfaced only by *running* A1–A8, and both are why those runs exist:

- **A1** — "every id must be $0" flagged the fallback, and told me to set `HARNESS_MODEL` to the
  value it already had. A daily alert about a model that is *supposed* to cost money is an alert
  you learn to ignore. Became `FREE_SEATS` (D13).
- **A8** — the unit ran, but `opencode` is not on systemd's `PATH`, so the first real scheduled
  run reported **blind**. `PATH` is now pinned in the unit. A monitor that fails on its first
  unattended run is the exact failure this document exists to prevent.

A third, found by reading the output of A2 rather than trusting it: the dedupe updated its
memory but the alert did not depend on it, so a dead id notified on every run. Fixed —
three consecutive runs now yield one notification, while the exit code stays `3` so alignment
still fails.

Open, deliberately: versioning `~/.config/opencode`; whether `check-model-price.sh` becomes a
thin alias over the new script; and whether `--scan` should filter embed/rerank models out of
"new free ids", which are 24 of the 34 and none of them a usable seat.
