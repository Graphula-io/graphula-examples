#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
GRAPH="$DIR/saas-tiered-pricing.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$GRAPH" >/dev/null

"$GRAPHULA_BIN" cliffs "$GRAPH" \
  --axis seats --min 1 --max 500 --at 48 \
  --output effective_monthly_cost --output recommended_plan --output growth_seat_credit \
  --json > "$TMP/cliffs_seats.json"

"$GRAPHULA_BIN" atlas "$GRAPH" \
  --axis api_calls_k --min 0 --max 5000 \
  --output effective_monthly_cost --output recommended_plan --output billing_flags \
  --json > "$TMP/atlas_api.json"

"$GRAPHULA_BIN" atlas2d "$GRAPH" \
  --axis-x api_calls_k --min-x 0 --max-x 5000 \
  --axis-y storage_gb --min-y 0 --max-y 10000 \
  --output recommended_plan --output effective_monthly_cost \
  --json > "$TMP/atlas2d_plan.json"

"$GRAPHULA_BIN" optimize "$GRAPH" \
  --axis seats --min 1 --max 500 \
  --minimize effective_monthly_cost --where "recommended_plan==growth" \
  --output growth_seat_credit \
  --json > "$TMP/opt_monthly.json"

"$GRAPHULA_BIN" optimize "$GRAPH" \
  --axis seats --min 1 --max 500 \
  -c billing_cycle=annual \
  --minimize effective_monthly_cost --where "recommended_plan==growth" \
  --output growth_seat_credit \
  --json > "$TMP/opt_annual.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x api_calls_k --min-x 0 --max-x 5000 --at-x 250 \
  --axis-y storage_gb --min-y 0 --max-y 10000 --at-y 500 \
  --weight-x 1 --weight-y 1 --step 1 \
  --target "recommended_plan==growth" \
  --output effective_monthly_cost --output recommended_plan \
  --json > "$TMP/flip_growth.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x api_calls_k --min-x 0 --max-x 5000 --at-x 250 \
  --axis-y storage_gb --min-y 0 --max-y 10000 --at-y 500 \
  --weight-x 1 --weight-y 1 --step 1 \
  --target "recommended_plan==scale" \
  --output effective_monthly_cost --output recommended_plan \
  --json > "$TMP/flip_scale.json"

"$GRAPHULA_BIN" atlas "$GRAPH" \
  --axis api_calls_k --min 0 --max 5000 \
  -c contract_tier=starter \
  --output effective_monthly_cost --output recommended_plan \
  --json > "$TMP/atlas_starter.json"

"$GRAPHULA_BIN" eval "$GRAPH" \
  -c contract_tier=starter -p api_calls_k=4501 \
  --output recommended_plan --output effective_monthly_cost \
  --json > "$TMP/eval_starter_over.json"

"$GRAPHULA_BIN" export-html "$GRAPH" \
  --axis-x api_calls_k --min-x 0 --max-x 5000 \
  --axis-y storage_gb --min-y 0 --max-y 10000 \
  --output recommended_plan --output effective_monthly_cost \
  --out "$TMP/atlas2d.html"

python3 -I -B - "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, sys

tmp = pathlib.Path(sys.argv[1])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

cliffs_seats = load("cliffs_seats.json")
prox = cliffs_seats["proximity"]
assert prox.get("nearest_lower") is None, prox
upper = prox["nearest_upper"]
assert Fraction(upper["distance"]) == 2, upper
ub = upper["boundary"]
assert Fraction(ub["at"]) == 50 and ub["kind"] == "cliff", ub
assert Fraction(ub["value_jumps"]["growth_seat_credit"]) == 180, ub
assert Fraction(ub["value_jumps"]["effective_monthly_cost"]) == Fraction(-355, 4), ub
assert ub["label_flips"]["recommended_plan"] == {"from": "starter", "to": "growth"}, ub

scale_b = next(
    b for b in cliffs_seats["boundaries"]
    if Fraction(b["at"]) == Fraction(1905, 8) and "recommended_plan" in b["label_flips"]
)
assert scale_b["label_flips"]["recommended_plan"] == {"from": "growth", "to": "scale"}, scale_b

atlas_api = load("atlas_api.json")
kinks = {Fraction(b["at"]) for b in atlas_api["boundaries"] if b["kind"] == "kink"}
assert {Fraction(100), Fraction(1000), Fraction(3000)}.issubset(kinks), kinks
flip_b = next(b for b in atlas_api["boundaries"] if "recommended_plan" in b["label_flips"])
assert Fraction(flip_b["at"]) == 2300, flip_b
assert flip_b["label_flips"]["recommended_plan"] == {"from": "starter", "to": "growth"}, flip_b
last_flags = atlas_api["regimes"][-1]["outputs"]["billing_flags"]["at_hi"]
assert set(last_flags["tags"]) == {"exceeds_starter_cap", "high_api_volume"}, last_flags

atlas2d = load("atlas2d_plan.json")
assert Fraction(atlas2d["total_area"]) == 50_000_000, atlas2d["total_area"]
area_sum = sum(Fraction(r["area"]) for r in atlas2d["regimes"])
frac_sum = sum(Fraction(r["area_fraction"]) for r in atlas2d["regimes"])
assert area_sum == Fraction(50_000_000), area_sum
assert frac_sum == 1, frac_sum
plans = {
    r["outputs"]["recommended_plan"]["at_witness"]["sym"]
    for r in atlas2d["regimes"]
    if r["outputs"]["recommended_plan"]["at_witness"]["status"] == "determined"
}
assert plans == {"starter", "growth", "scale"}, plans

opt_m = load("opt_monthly.json")["best"]
assert opt_m["attained"] is True and Fraction(opt_m["optimal_at"]) == 50, opt_m
assert Fraction(opt_m["objective_value"]) == Fraction(3021, 4), opt_m
assert Fraction(opt_m["outputs"]["growth_seat_credit"]["value"]) == 180, opt_m

opt_a = load("opt_annual.json")["best"]
assert opt_a["attained"] is True and Fraction(opt_a["optimal_at"]) == 50, opt_a
assert Fraction(opt_a["objective_value"]) == Fraction(3021, 4) * Fraction(17, 20), opt_a

fg = load("flip_growth.json")
assert fg["already_satisfied"] is False
assert fg["best"]["attained"] is True
assert Fraction(fg["best"]["target_at"]["x"]) == 2300 and Fraction(fg["best"]["target_at"]["y"]) == 500
assert Fraction(fg["best"]["weighted_l1_distance"]) == 2050
assert fg["best"]["actionable"]["target_at"] == fg["best"]["target_at"]

fs = load("flip_scale.json")
assert fs["best"]["attained"] is True
assert Fraction(fs["best"]["target_at"]["x"]) == 5000 and Fraction(fs["best"]["target_at"]["y"]) == 3000
assert Fraction(fs["best"]["weighted_l1_distance"]) == 7250

starter_atlas = load("atlas_starter.json")
st_bound = next(b for b in starter_atlas["boundaries"] if b["kind"] == "status_change")
assert Fraction(st_bound["at"]) == 4500, st_bound
exp_msg = "starter plan capped at 4500k monthly API calls"
st_last = starter_atlas["regimes"][-1]["outputs"]
assert st_last["recommended_plan"]["at_hi"] == {"status": "outsideScope", "boundary": exp_msg}
assert st_last["effective_monthly_cost"]["at_hi"] == {"status": "outsideScope", "boundary": exp_msg}

ev = load("eval_starter_over.json")["outputs"]
assert ev["recommended_plan"] == {"status": "outsideScope", "boundary": exp_msg}
assert ev["effective_monthly_cost"] == {"status": "outsideScope", "boundary": exp_msg}

html = (tmp / "atlas2d.html").read_text(encoding="utf-8")
assert "<!DOCTYPE html>" in html and "<svg" in html and "<polygon" in html
assert "http://" not in html and "https://" not in html

print("[saas-tiered-pricing] PASS (cliffs=50/238.125, 24-regime 2D atlas, optimize=3021/4, flip2d L1=2050/7250, outsideScope=4500)")
PY
