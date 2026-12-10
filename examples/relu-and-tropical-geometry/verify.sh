#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
RELU="$DIR/relu-2d-safety.json"
TROP="$DIR/tropical-grobner-fan.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$RELU" >/dev/null
"$GRAPHULA_BIN" validate "$TROP" >/dev/null

"$GRAPHULA_BIN" atlas2d "$RELU" \
  --axis-x x1 --min-x -10 --max-x 10 \
  --axis-y x2 --min-y -10 --max-y 10 \
  --output verdict --output active_neurons \
  --json > "$TMP/relu_atlas.json"

"$GRAPHULA_BIN" atlas2d "$RELU" \
  --axis-x x1 --min-x -10 --max-x 10 \
  --axis-y x2 --min-y -10 --max-y 10 \
  -c shield_mode=bypass \
  --output verdict \
  --json > "$TMP/relu_bypass.json"

"$GRAPHULA_BIN" flip2d "$RELU" \
  --axis-x x1 --min-x -10 --max-x 10 --at-x 4 \
  --axis-y x2 --min-y -10 --max-y 10 --at-y 0 \
  --weight-x 1 --weight-y 1 \
  --target "verdict==safe" \
  --output unsafe_logit --output active_neurons \
  --json > "$TMP/relu_flip.json"

"$GRAPHULA_BIN" eval "$RELU" \
  -p x1=4 -p x2=16/7 \
  --output verdict --output unsafe_logit \
  --json > "$TMP/relu_eval_target.json"

"$GRAPHULA_BIN" atlas2d "$TROP" \
  --axis-x wx --min-x -6 --max-x 6 \
  --axis-y wy --min-y -6 --max-y 6 \
  --output trop_val --output initial_monomial \
  --json > "$TMP/trop_atlas.json"

"$GRAPHULA_BIN" export-html "$RELU" \
  --axis-x x1 --min-x -10 --max-x 10 \
  --axis-y x2 --min-y -10 --max-y 10 \
  --flip-at-x 4 --flip-at-y 0 --target "verdict==safe" \
  --output verdict --output active_neurons \
  --out "$TMP/relu.html"

"$GRAPHULA_BIN" export-html "$TROP" \
  --axis-x wx --min-x -6 --max-x 6 \
  --axis-y wy --min-y -6 --max-y 6 \
  --output trop_val --output initial_monomial \
  --out "$TMP/trop.html"

python3 -I -B - "$TMP" "$TROP" "$GRAPHULA_BIN" <<'PY'
from fractions import Fraction
import json, pathlib, subprocess, sys

tmp = pathlib.Path(sys.argv[1])
trop_path = sys.argv[2]
cli = sys.argv[3]
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

# 1. ReLU 2D safety partition, activation signatures, and bypass circumstance
relu_atlas = load("relu_atlas.json")
assert Fraction(relu_atlas["total_area"]) == 400
assert sum(Fraction(r["area"]) for r in relu_atlas["regimes"]) == 400
assert sum(Fraction(r["area_fraction"]) for r in relu_atlas["regimes"]) == 1
verdicts = {r["outputs"]["verdict"]["at_witness"]["sym"] for r in relu_atlas["regimes"]}
assert {"safe", "unsafe"}.issubset(verdicts), verdicts
sigs = {frozenset(r["outputs"]["active_neurons"]["at_witness"]["tags"]) for r in relu_atlas["regimes"]}
assert len(sigs) >= 4, sigs

relu_bypass = load("relu_bypass.json")
assert len(relu_bypass["regimes"]) == 1
assert relu_bypass["regimes"][0]["outputs"]["verdict"]["at_witness"]["sym"] == "bypassed"

# 2. Exact L1 ReLU counterfactual escape from (4, 0) -> (4, 16/7)
flip = load("relu_flip.json")
assert flip["already_satisfied"] is False
best = flip["best"]
assert Fraction(best["weighted_l1_distance"]) == Fraction(16, 7), best
assert Fraction(best["target_at"]["x"]) == 4 and Fraction(best["target_at"]["y"]) == Fraction(16, 7), best
ev_target = load("relu_eval_target.json")["outputs"]
assert ev_target["verdict"]["sym"] == "safe" and Fraction(ev_target["unsafe_logit"]["value"]) == 0, ev_target

# 3. Tropical Grobner fan covers all 6 chambers and matches eval at every witness
trop = load("trop_atlas.json")
assert Fraction(trop["total_area"]) == 144
assert sum(Fraction(r["area"]) for r in trop["regimes"]) == 144
assert sum(Fraction(r["area_fraction"]) for r in trop["regimes"]) == 1
chambers = {}
for r in trop["regimes"]:
    area = Fraction(r["area"])
    assert area > 0
    mono = r["outputs"]["initial_monomial"]["at_witness"]["sym"]
    chambers[mono] = chambers.get(mono, Fraction(0)) + area
    wx, wy = r["witness"]["x"], r["witness"]["y"]
    ev = json.loads(subprocess.check_output([
        cli, "eval", trop_path, "-p", f"wx={wx}", "-p", f"wy={wy}",
        "--output", "trop_val", "--output", "initial_monomial", "--json",
    ], text=True))
    assert r["outputs"]["initial_monomial"]["at_witness"] == ev["outputs"]["initial_monomial"], r["index"]
    assert r["outputs"]["trop_val"]["at_witness"] == ev["outputs"]["trop_val"], r["index"]

assert set(chambers) == {"m_1", "m_x", "m_y", "m_xy", "m_x2", "m_y2"}, chambers
assert all(a > 0 for a in chambers.values()), chambers

# 4. Self-contained zero-CDN HTML
for name in ("relu.html", "trop.html"):
    doc = (tmp / name).read_text(encoding="utf-8")
    assert "<!DOCTYPE html>" in doc and "<svg" in doc and "<polygon" in doc
    assert "http://" not in doc and "https://" not in doc

print("[relu-and-tropical-geometry] PASS (ReLU 16/7 escape, >=4 activation signatures, 6 positive-area Grobner chambers, zero-CDN HTML)")
PY
