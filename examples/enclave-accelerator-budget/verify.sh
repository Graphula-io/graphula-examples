#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
GRAPH="$DIR/enclave-accelerator-budget.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$GRAPH" >/dev/null

"$GRAPHULA_BIN" atlas2d "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 \
  -c capability_level=none \
  --output ratification_verdict --output enclave_tags \
  --json > "$TMP/atlas_none.json"

"$GRAPHULA_BIN" atlas2d "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 \
  --output tile_cycle_cost --output cycle_headroom --output ratification_verdict --output enclave_tags \
  --json > "$TMP/atlas_default.json"

"$GRAPHULA_BIN" optimize2d "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 \
  --maximize inner_dim_k --where "ratification_verdict==ratified" \
  --output ratification_verdict \
  --json > "$TMP/opt_8x8.json"

"$GRAPHULA_BIN" optimize2d "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 \
  -c tile_shape=16x16 \
  --maximize inner_dim_k --where "ratification_verdict==ratified" \
  --output ratification_verdict \
  --json > "$TMP/opt_16x16.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 --at-x 48 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 --at-y 600 \
  --weight-x 1 --weight-y 1 --step 1 \
  --target "ratification_verdict==ratified" \
  --output tile_cycle_cost --output cycle_headroom --output ratification_verdict \
  --json > "$TMP/flip_ratified.json"

"$GRAPHULA_BIN" export-html "$GRAPH" \
  --axis-x inner_dim_k --min-x 1 --max-x 64 \
  --axis-y cycle_budget --min-y 100 --max-y 4000 \
  --output ratification_verdict --output enclave_tags --output cycle_headroom \
  --out "$TMP/atlas2d.html"

python3 -I -B - "$TMP" "$GRAPH" "$GRAPHULA_BIN" <<'PY'
from fractions import Fraction
import json, pathlib, subprocess, sys

tmp = pathlib.Path(sys.argv[1])
graph_path = sys.argv[2]
cli = sys.argv[3]
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

# 1. capability_level=none collapses 2D sweep to 1 flat outsideScope regime
none_atlas = load("atlas_none.json")
assert len(none_atlas["regimes"]) == 1, none_atlas["regimes"]
assert none_atlas["adjacencies"] == [], none_atlas["adjacencies"]
assert Fraction(none_atlas["regimes"][0]["area_fraction"]) == 1
for out_id in ("ratification_verdict", "enclave_tags"):
    assert none_atlas["regimes"][0]["outputs"][out_id]["at_witness"]["status"] == "outsideScope"

# 2. Default 8x8 2D sweep conserves exact area and agrees with eval at every witness
def_atlas = load("atlas_default.json")
assert Fraction(sum(Fraction(r["area_fraction"]) for r in def_atlas["regimes"])) == 1
seen_verdicts = set()
outputs = ["tile_cycle_cost", "cycle_headroom", "ratification_verdict", "enclave_tags"]
for r in def_atlas["regimes"]:
    wx, wy = r["witness"]["x"], r["witness"]["y"]
    cmd = [cli, "eval", graph_path, "-p", f"inner_dim_k={wx}", "-p", f"cycle_budget={wy}"]
    for o in outputs:
        cmd.extend(["--output", o])
    cmd.append("--json")
    ev = json.loads(subprocess.check_output(cmd, text=True))
    for o in outputs:
        assert r["outputs"][o]["at_witness"] == ev["outputs"][o], (r["index"], o)
    seen_verdicts.add(r["outputs"]["ratification_verdict"]["at_witness"]["sym"])
assert {"ratified", "budget_exceeded"}.issubset(seen_verdicts), seen_verdicts

# 3. 2D optimization across tile_shape=8x8 (64) and 16x16 (2018/37)
opt8 = load("opt_8x8.json")["best"]
assert opt8["attained"] is True and Fraction(opt8["objective_value"]) == 64, opt8
opt16 = load("opt_16x16.json")["best"]
assert opt16["attained"] is True and Fraction(opt16["objective_value"]) == Fraction(2018, 37), opt16

# 4. Counterfactual recovery from (48, 600) to ratified
flip = load("flip_ratified.json")
assert flip["already_satisfied"] is False
best = flip["best"]
assert best["attained"] is True
assert Fraction(best["target_at"]["x"]) == Fraction(95, 9) and Fraction(best["target_at"]["y"]) == 600
step_best = best["actionable"]
assert Fraction(step_best["target_at"]["x"]) == 10 and Fraction(step_best["target_at"]["y"]) == 600
assert step_best["outputs"]["ratification_verdict"]["sym"] == "ratified"
assert Fraction(step_best["outputs"]["cycle_headroom"]["value"]) == 20

# 5. Self-contained zero-CDN HTML
html = (tmp / "atlas2d.html").read_text(encoding="utf-8")
assert "<!DOCTYPE html>" in html and "<svg" in html and "<polygon" in html
assert "http://" not in html and "https://" not in html

print("[enclave-accelerator-budget] PASS (capability=none collapse, witness parity, opt=2018/37, flip=95/9->10)")
PY
