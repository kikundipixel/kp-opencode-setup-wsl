#!/usr/bin/env bash
# check-model-alignment.sh — verify live OpenCode model routing against the policy.
#
# The policy lives in ONE place: ~/.config/opencode/model-policy.env. This
# script READS that file. It deliberately restates no model id of its own — a
# guard that hardcodes the ids it checks is a second source of truth, and it
# drifts silently. (The previous version of this script did exactly that, and
# because it compared ids as substrings it could not tell
# `minimax-m3` from `minimax-m3.1-flash-free` — so it reported "aligned" while
# checking for a model that nothing was pinned to.)
#
# Exit 0 = aligned; 1 = drift.
#
# Override paths for testing:
#   OPENCODE_JSON, OPENCODE_AGENTS_DIR, OPENCODE_AGENTS_MD, MODEL_POLICY

set -u

CONFIG="${OPENCODE_JSON:-$HOME/.config/opencode/opencode.json}"
AGENTS_DIR="${OPENCODE_AGENTS_DIR:-$HOME/.config/opencode/agents}"
GLOBAL="${OPENCODE_AGENTS_MD:-$HOME/.config/opencode/AGENTS.md}"
POLICY="${MODEL_POLICY:-$HOME/.config/opencode/model-policy.env}"

fail=0
ok()  { printf 'PASS  %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }

# --- 0. the policy file is the source of truth ----------------------------
if [ ! -f "$POLICY" ]; then
  bad "policy file not found: $POLICY"
  echo "RESULT: DRIFT — fix the FAIL lines above"
  exit 1
fi
# shellcheck disable=SC1090
. "$POLICY" || { bad "policy file did not load: $POLICY"; exit 1; }

for var in HARNESS_MODEL IMPLEMENT_MODEL DISPATCH_MODEL STRONG_MODEL FREE_MODEL FALLBACK_MODEL; do
  eval "value=\${$var:-}"
  if [ -z "$value" ]; then
    bad "policy file does not define $var"
  else
    ok "policy defines $var = $value"
  fi
done
[ "${fail:-0}" -eq 0 ] || { echo "RESULT: DRIFT — fix the FAIL lines above"; exit 1; }

# Every id the policy names, and the only ones any file is allowed to name.
ALLOWED="$HARNESS_MODEL $IMPLEMENT_MODEL $DISPATCH_MODEL $STRONG_MODEL $FREE_MODEL $FALLBACK_MODEL"

# --- 1-2. harness default -------------------------------------------------
if [ ! -f "$CONFIG" ]; then
  bad "config not found: $CONFIG"
else
  models=$(python3 - "$CONFIG" <<'PY'
import json, sys
try:
    c = json.load(open(sys.argv[1]))
except Exception as e:
    print(f"PARSE_ERROR\t{e}")
    raise SystemExit
print(c.get("model", "<missing>"))
print(c.get("small_model", "<missing>"))
PY
)
  m=$(printf '%s\n' "$models" | sed -n '1p')
  sm=$(printf '%s\n' "$models" | sed -n '2p')
  [ "$m" = "$HARNESS_MODEL" ]  && ok "opencode.json model = $m"        || bad "opencode.json model = $m (want $HARNESS_MODEL)"
  [ "$sm" = "$HARNESS_MODEL" ] && ok "opencode.json small_model = $sm" || bad "opencode.json small_model = $sm (want $HARNESS_MODEL)"
fi

# --- 3-4. agent pins ------------------------------------------------------
# Whole-line comparison. A substring comparison cannot tell
# `minimax-m3` from `minimax-m3.1-flash-free`, which is the one distinction
# this policy turns on.
if [ ! -d "$AGENTS_DIR" ]; then
  bad "agents dir not found: $AGENTS_DIR"
else
  off_policy=0
  unpinned=0
  for f in "$AGENTS_DIR"/*.md; do
    [ -e "$f" ] || continue
    name=$(basename "$f")
    pin=$(grep -m1 '^model:' "$f" 2>/dev/null | sed 's/^model:[[:space:]]*//')
    if [ -z "$pin" ]; then
      bad "$name has no model pin"
      unpinned=$((unpinned + 1))
      continue
    fi
    # shellcheck disable=SC2086
    case " $ALLOWED " in
      *" $pin "*) : ;;
      *) bad "$name pins '$pin', which the policy does not name"; off_policy=$((off_policy + 1)) ;;
    esac
  done
  [ "$off_policy" -eq 0 ] && ok "every agent pins a model the policy names"
  [ "$unpinned"  -eq 0 ] && ok "every agent file has a model pin"

  for a in "Socrates - Deep Interrogator" "Asclepius - Diagnostician"; do
    f="$AGENTS_DIR/$a.md"
    if [ -f "$f" ] && grep -qxF "model: $STRONG_MODEL" "$f"; then
      ok "$a pinned to $STRONG_MODEL"
    else
      bad "$a is not pinned to $STRONG_MODEL"
    fi
  done
fi

# --- 5. the global rule points at the policy ------------------------------
# The global AGENTS.md must NOT restate a model id: an id quoted in two
# places is an id that can drift. It must point at the policy file instead.
if [ ! -f "$GLOBAL" ]; then
  bad "global AGENTS.md not found: $GLOBAL"
else
  if grep -qF "model-policy.env" "$GLOBAL"; then
    ok "global rule points at the policy file"
  else
    bad "global rule does not point at $POLICY"
  fi
  if grep -qE 'opencode-go/[A-Za-z0-9._-]+' "$GLOBAL"; then
    bad "global rule restates a model id — edit $POLICY instead"
  else
    ok "global rule restates no model id"
  fi
fi

# --- 6. the free model is still free --------------------------------------
# The substitution is justified only while it costs nothing. When this fails,
# DISPATCH_MODEL and STRONG_MODEL revert to FALLBACK_MODEL in the policy file.
PRICE_OUT=$("$HOME/.config/opencode/check-model-price.sh" "$FREE_MODEL" 2>&1) && PRICE_RC=0 || PRICE_RC=$?
case "$PRICE_RC" in
  0) ok "FREE_MODEL is still free ($PRICE_OUT)" ;;
  2) ok "FREE_MODEL price not verified ($PRICE_OUT) — cannot separate offline from drift" ;;
  *) bad "FREE_MODEL problem ($PRICE_OUT) — set DISPATCH_MODEL and STRONG_MODEL to $FALLBACK_MODEL in $POLICY" ;;
esac

# --- 7. the daily watch's latest verdict ----------------------------------
# The watch writes one status line per run. A dead or paid $0 seat is the
# agent's business BEFORE it does any work, so it fails alignment. A stale or
# absent verdict passes with a note: the watch failing to run is a different
# fault, and its own blind-alert covers it.
WATCH_STATUS="${WATCH_STATUS:-$HOME/.config/opencode/state/free-model-watch.status}"
if [ ! -f "$WATCH_STATUS" ]; then
  ok "free-model watch: never run (no status file) — run scripts/free-model-watch.sh --check"
else
  w_ts=$(sed -n 's/^ts=\([^ ]*\).*/\1/p' "$WATCH_STATUS" | head -1)
  w_worst=$(sed -n 's/.*worst=\([^ ]*\).*/\1/p' "$WATCH_STATUS" | head -1)
  w_detail=$(sed -n 's/.*detail=//p' "$WATCH_STATUS" | head -1)
  fresh=1
  ts_s=$(date -d "$w_ts" +%s 2>/dev/null || echo 0)
  [ "${ts_s:-0}" -gt 0 ] || fresh=0
  [ "$fresh" -eq 1 ] && [ $(( $(date +%s) - ts_s )) -gt $((48*3600)) ] && fresh=0
  case "$w_worst" in
    dead|typo|paid)
      bad "free-model watch: worst=$w_worst ($w_detail) — fix model-policy.env" ;;
    blind)
      ok "free-model watch: last run could not check ($w_detail)" ;;
    *)
      if [ "$fresh" -eq 1 ]; then
        ok "free-model watch: fresh (worst=$w_worst)"
      else
        ok "free-model watch: no recent verdict (timer may not have run) — run scripts/free-model-watch.sh --check"
      fi ;;
  esac
fi

if [ "$fail" -eq 0 ]; then
  echo "RESULT: aligned"
else
  echo "RESULT: DRIFT — fix the FAIL lines above"
fi
exit "$fail"
