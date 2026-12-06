#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
GRAPH="$DIR/derived-categorization.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$GRAPH" >/dev/null

"$GRAPHULA_BIN" atlas "$GRAPH" \
  --axis anomaly_score --min 0 --max 100 \
  --circumstance has_credential_prompt=true \
  --param trust_score=20 --param entity_age_days=5 \
  --output composite_risk --output derived_tags --output verdict \
  --json > "$TMP/cat_atlas.json"

"$GRAPHULA_BIN" atlas "$GRAPH" \
  --axis anomaly_score --min 0 --max 100 \
  --circumstance override_policy=blocklist \
  --param entity_age_days=missing \
  --output verdict \
  --json > "$TMP/cat_pruned.json"

"$GRAPHULA_BIN" diff "$GRAPH" \
  --axis anomaly_score --min 0 --max 100 \
  --a-circumstance has_credential_prompt=false --a-param anomaly_score=65 --a-param trust_score=20 --a-param entity_age_days=30 \
  --b-circumstance has_credential_prompt=true --b-param anomaly_score=65 --b-param trust_score=20 --b-param entity_age_days=5 \
  --output composite_risk --output derived_tags --output verdict \
  --json > "$TMP/cat_diff.json"

"$GRAPHULA_BIN" atlas2d "$GRAPH" \
  --axis-x anomaly_score --min-x 0 --max-x 100 \
  --axis-y trust_score --min-y 0 --max-y 100 \
  --output verdict --output derived_tags \
  --json > "$TMP/cat_2d.json"

"$GRAPHULA_BIN" flip "$GRAPH" \
  --axis anomaly_score --min 0 --max 100 --at 75 \
  --param trust_score=20 --step 0.01 \
  --target "verdict==allow" --output composite_risk \
  --json > "$TMP/flip_1d.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x anomaly_score --min-x 0 --max-x 100 --at-x 75 \
  --axis-y trust_score --min-y 0 --max-y 100 --at-y 20 \
  --weight-x 1 --weight-y 1 --step 1 \
  --target "verdict==allow" --output composite_risk \
  --json > "$TMP/flip_2d_unit.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x anomaly_score --min-x 0 --max-x 100 --at-x 75 \
  --axis-y trust_score --min-y 0 --max-y 100 --at-y 20 \
  --weight-x 3 --weight-y 1 \
  --target "verdict==allow" --output composite_risk \
  --json > "$TMP/flip_2d_weighted.json"

"$GRAPHULA_BIN" export-html "$GRAPH" \
  --axis-x anomaly_score --min-x 0 --max-x 100 \
  --axis-y trust_score --min-y 0 --max-y 100 \
  --output verdict --output derived_tags \
  --out "$TMP/cat_2d.html"

python3 -I -B - "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, sys

tmp = pathlib.Path(sys.argv[1])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

cat_atlas = load("cat_atlas.json")
cat_pruned = load("cat_pruned.json")
cat_diff = load("cat_diff.json")
cat_2d = load("cat_2d.json")
flip_1d = load("flip_1d.json")
flip_2d_u = load("flip_2d_unit.json")
flip_2d_w = load("flip_2d_weighted.json")
html_2d = (tmp / "cat_2d.html").read_text(encoding="utf-8")

# 1. 1D label_flip + tag_flips + blocklist cone-of-influence pruning + scenario diff
boundaries = {b["at"]: b for b in cat_atlas["boundaries"]}
assert boundaries["340/13"]["kind"] == "label_flip"
assert boundaries["340/13"]["label_flips"]["verdict"] == {"from": "allow", "to": "review"}
assert boundaries["740/13"]["kind"] == "label_flip"
assert boundaries["740/13"]["label_flips"]["verdict"] == {"from": "review", "to": "block"}
assert boundaries["740/13"]["tag_flips"]["derived_tags"]["added"] == ["escalation_required"]
assert boundaries["70"]["kind"] == "label_flip"
assert boundaries["70"]["tag_flips"]["derived_tags"]["added"] == ["high_anomaly"]
assert len(cat_pruned["regimes"]) == 1
assert cat_pruned["regimes"][0]["outputs"]["verdict"]["formula"]["sym"] == "block"

assert cat_diff["a"]["outputs"]["verdict"]["sym"] == "review"
assert cat_diff["b"]["outputs"]["verdict"]["sym"] == "block"
assert cat_diff["label_changes"]["verdict"] == {"from": "review", "to": "block"}
assert "escalation_required" in cat_diff["tag_changes"]["derived_tags"]["added"]

# 2. Exact 2D convex-polygon area conservation
cat_area = sum((Fraction(r["area"]) for r in cat_2d["regimes"]), Fraction(0))
assert cat_area == Fraction(cat_2d["total_area"]) == Fraction(10000), cat_area
assert len(cat_2d["adjacencies"]) >= 4

# 3. Exact 1D & 2D weighted-L1 counterfactual flips + verified discrete step snapping
assert Fraction(flip_1d["best"]["delta"]) == Fraction(-135, 13), flip_1d["best"]
assert flip_1d["best"]["actionable"]["target_at"] == "64.61", flip_1d["best"]
assert flip_1d["best"]["actionable"]["outputs"]["verdict"]["sym"] == "allow"

assert Fraction(flip_2d_u["best"]["delta_x"]) == Fraction(-135, 13)
assert Fraction(flip_2d_u["best"]["delta_y"]) == Fraction(0)
assert flip_2d_u["best"]["attained"] is False
assert flip_2d_u["best"]["actionable"]["target_at"] == {"x": "64", "y": "20"}
assert flip_2d_u["best"]["actionable"]["outputs"]["verdict"]["sym"] == "allow"

assert Fraction(flip_2d_w["best"]["delta_x"]) == Fraction(0)
assert Fraction(flip_2d_w["best"]["delta_y"]) == Fraction(135, 7)

# 4. Zero-CDN interactive 2D polytope HTML
assert "<!DOCTYPE html>" in html_2d and "<svg" in html_2d and "<polygon" in html_2d
assert "http://" not in html_2d and "https://" not in html_2d

print("[derived-categorization] PASS (derived tags, override pruning, 2D polytopes, 1D/2D weighted flips, zero-CDN HTML)")
PY

# Discriminating negative check: numeric constraint on Sym node must fail closed
if "$GRAPHULA_BIN" optimize "$GRAPH" \
  --axis anomaly_score --min 0 --max 100 \
  --maximize composite_risk --where "verdict>=10" >"$TMP/bad_type.out" 2>"$TMP/bad_type.err"; then
  echo "FAIL: numeric constraint on Sym node was unexpectedly accepted" >&2
  exit 1
fi
if ! grep -qi "type mismatch" "$TMP/bad_type.err"; then
  echo "FAIL: expected type mismatch diagnostic, got: $(cat "$TMP/bad_type.err")" >&2
  exit 1
fi
