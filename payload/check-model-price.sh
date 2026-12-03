#!/usr/bin/env bash
# check-model-price.sh — is this model still $0, and can this install still
# route to it at all?
#
# The model id comes from model-policy.env (FREE_MODEL) unless one is given, so
# the script never restates an id: there is one place to edit.
#
# Usage: check-model-price.sh [model-id] [provider]
#   model-id may be bare (beam-free) or full (opencode-go/beam-free); a full id
#   wins over the second argument.
#
# Exit 0 = routable and free        1 = routable, no longer free
#      2 = could not check          3 = catalogued on models.dev, NOT routable
#                                      here — a dead id
#      4 = in neither — an unknown id, i.e. a typo, not a removal
#
# Order matters. The catalog is read FIRST, because that is what lets the script
# tell a removed model (3) from a typo (4). An earlier version checked
# routability first and then printed "listed on models.dev but NOT routable" — a
# claim it had exited before verifying. A typo read exactly like a dead model.
set -euo pipefail

POLICY="${MODEL_POLICY:-$HOME/.config/opencode/model-policy.env}"
if [ -f "$POLICY" ]; then
  # shellcheck disable=SC1090
  . "$POLICY"
fi

arg="${1:-${FREE_MODEL:-}}"
[ -n "$arg" ] || { echo "no model id to check" >&2; exit 2; }

if [[ "$arg" == */* ]]; then
  PROVIDER="${arg%%/*}"
  MODEL="${arg#*/}"
else
  MODEL="$arg"
  PROVIDER="${2:-opencode-go}"
fi
FULL="$PROVIDER/$MODEL"

CATALOG="$(mktemp)"
trap 'rm -f "$CATALOG"' EXIT
if ! curl -sf --max-time 30 'https://models.dev/api.json?type=all' -o "$CATALOG"; then
  echo "$FULL: could not check — models.dev unreachable" >&2
  exit 2
fi

# Step 1 — the catalog: is the id listed, and what does it cost?
if ! CATALOG_LINE=$(python3 - "$CATALOG" "$PROVIDER" "$MODEL" <<'PY'
import json, sys
path, provider, model = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    d = json.load(open(path))
except Exception as e:
    print(f"error {e}")
    raise SystemExit(0)
entry = ((d.get(provider) or {}).get("models") or {}).get(model)
if entry is None:
    print("notlisted")
    raise SystemExit(0)
c = entry.get("cost") or {}
vals = {k: (c.get(k) or 0) for k in ("input", "output", "cache_read")}
free = all(v == 0 for v in vals.values())
print(f"in={vals['input']} out={vals['output']} cache={vals['cache_read']} "
      f"{'free' if free else 'paid'}")
PY
); then
  echo "$FULL: could not check — unreadable catalog" >&2
  exit 2
fi

case "$CATALOG_LINE" in
  notlisted) LISTED=no; PRICES="" ;;
  in=*)      LISTED=yes; PRICES="$CATALOG_LINE" ;;
  *)         echo "$FULL: could not check — unreadable catalog" >&2; exit 2 ;;
esac

# Step 2 — is it routable from this install?
ROUTABLE=unknown
if command -v opencode >/dev/null 2>&1; then
  if opencode models 2>/dev/null | grep -Fxq "$FULL"; then
    ROUTABLE=yes
  else
    ROUTABLE=no
  fi
else
  echo "warning: 'opencode' not on PATH, routability was not checked" >&2
fi

# Step 3 — say the true thing.
if [ "$LISTED" = no ] && [ "$ROUTABLE" = no ]; then
  echo "$FULL: unknown id — in neither the models.dev catalog nor 'opencode models' (typo?)"
  exit 4
fi
if [ "$LISTED" = yes ] && [ "$ROUTABLE" = no ]; then
  echo "$FULL: catalogued on models.dev but NOT routable here (absent from 'opencode models') — dead id"
  exit 3
fi
if [ "$LISTED" = no ]; then
  echo "$FULL: routable here but absent from the models.dev catalog — price unknown" >&2
  exit 2
fi

case "$PRICES" in
  *' free') echo "$FULL  ${PRICES% free}  ->  FREE"; exit 0 ;;
  *)        echo "$FULL  ${PRICES% paid}  ->  NO LONGER FREE"; exit 1 ;;
esac
