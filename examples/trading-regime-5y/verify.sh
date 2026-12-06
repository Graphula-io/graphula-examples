#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
GRAPH="$DIR/trading-regime-v1.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

python3 -I -B "$DIR/generate.py" --out-dir "$TMP/data"

"$GRAPHULA_BIN" validate "$GRAPH" >/dev/null

"$GRAPHULA_BIN" calibrate "$GRAPH" --input "$TMP/data/train_2021_2023.jsonl" --output verdict --positive buy --json > "$TMP/cal_train.json"
"$GRAPHULA_BIN" calibrate "$GRAPH" --input "$TMP/data/calib_2024.jsonl" --output verdict --positive buy --json > "$TMP/cal_calib.json"
"$GRAPHULA_BIN" calibrate "$GRAPH" --input "$TMP/data/shock_2025_h1.jsonl" --output verdict --positive buy --json > "$TMP/cal_shock.json"
"$GRAPHULA_BIN" calibrate "$GRAPH" --input "$TMP/data/test_2025_h2.jsonl" --output verdict --positive buy --json > "$TMP/cal_test.json"

"$GRAPHULA_BIN" tune "$GRAPH" --input "$TMP/data/train_2021_2023.jsonl" --param rev_weight --output verdict --positive buy --objective f1 --json > "$TMP/tune_1d.json"

"$GRAPHULA_BIN" tune2d "$GRAPH" \
  --input "$TMP/data/calib_2024.jsonl" \
  --param-x rev_weight --param-y buy_threshold \
  --output verdict --positive buy --objective f1 \
  --max-cells 250000 \
  --html "$TMP/tune2d.html" --json > "$TMP/tune_2d.json"

"$GRAPHULA_BIN" flip2d "$GRAPH" \
  --axis-x mean_rev_score --min-x -100 --max-x 100 --at-x 65 \
  --axis-y realized_vol_20d --min-y 0 --max-y 50 --at-y 23.5 \
  --param trend_score=-20 --param rev_weight=80 --param buy_threshold=45 \
  --target "verdict==hold" --output verdict --json > "$TMP/flip_2d.json"

"$GRAPHULA_BIN" explain "$GRAPH" \
  --param mean_rev_score=85 --param trend_score=-15 --param realized_vol_20d=38.5 --param band_pos_pct=4 \
  --param rev_weight=80 --param buy_threshold=45 \
  --output signal_score --output verdict --output risk_tags --json > "$TMP/exp_shock.json"

"$GRAPHULA_BIN" explain "$GRAPH" \
  --circumstance risk_override=circuit_breaker \
  --param mean_rev_score=85 --param trend_score=20 --param realized_vol_20d=14 --param band_pos_pct=5 \
  --param rev_weight=80 --param buy_threshold=45 \
  --output signal_score --output verdict --output risk_tags \
  --target "verdict==buy" --step 1 --json > "$TMP/exp_locked.json"

"$GRAPHULA_BIN" export-html "$GRAPH" \
  --axis-x mean_rev_score --min-x -100 --max-x 100 \
  --axis-y realized_vol_20d --min-y 0 --max-y 45 \
  --param trend_score=-10 --param rev_weight=85 --param buy_threshold=35 --param sell_threshold=-35 \
  --output verdict --output risk_tags \
  --out "$TMP/atlas2d.html"

python3 -I -B - "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, sys

tmp = pathlib.Path(sys.argv[1])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

cal_train = load("cal_train.json")
cal_calib = load("cal_calib.json")
cal_shock = load("cal_shock.json")
cal_test = load("cal_test.json")
tune_1d = load("tune_1d.json")
tune_2d = load("tune_2d.json")
flip_2d = load("flip_2d.json")
exp_shock = load("exp_shock.json")
exp_locked = load("exp_locked.json")
atlas_html = (tmp / "atlas2d.html").read_text(encoding="utf-8")
tune_html = (tmp / "tune2d.html").read_text(encoding="utf-8")

# 1. Exact outsideScope regime-shift detection across time-ordered splits
assert cal_train["primary"]["labeled_records"] == 3855 and cal_train["primary"]["outside_scope_records"] == 0, cal_train["primary"]
assert cal_calib["primary"]["labeled_records"] == 1260 and cal_calib["primary"]["outside_scope_records"] == 0, cal_calib["primary"]
assert cal_shock["primary"]["labeled_records"] == 595 and cal_shock["primary"]["outside_scope_records"] == 264, cal_shock["primary"]
assert cal_test["primary"]["labeled_records"] == 610 and cal_test["primary"]["outside_scope_records"] == 230, cal_test

# 2. 1D exact tune proves mean reversion strongly improves F1 over naive default
assert Fraction(tune_1d["best"]["f1"]) == Fraction(3375, 10000), tune_1d["best"]

# 3. 2D exact tune conserves total area 7000 and recovers exact optimal polygon
assert tune_2d["total_area"] == "7000", tune_2d
assert tune_2d["cells_count"] == 83449, tune_2d
assert Fraction(tune_2d["best"]["f1"]) == Fraction(109, 247), tune_2d["best"]

# 4. Exact 2D counterfactual flip finds vol_guard (+2.5) cheaper than score move (-3.75)
assert flip_2d["already_satisfied"] is False
assert Fraction(flip_2d["best"]["weighted_l1_distance"]) == Fraction(5, 2), flip_2d["best"]
assert flip_2d["best"]["delta_x"] == "0" and flip_2d["best"]["delta_y"] == "2.5"
assert "verdict:volatility_halt_hold" in flip_2d["best"]["active_branches"]

# 5. Volatility shock bar fails closed as outsideScope; circuit breaker locks hold
assert exp_shock["base_outputs"]["verdict"]["status"] == "outsideScope", exp_shock
assert exp_locked["base_outputs"]["verdict"]["sym"] == "hold" and exp_locked["stability"] == "stable", exp_locked

# 6. Zero-CDN self-contained interactive HTML outputs
assert "<!DOCTYPE html>" in atlas_html and "<svg" in atlas_html and "<polygon" in atlas_html
assert "<!DOCTYPE html>" in tune_html and "<svg" in tune_html and "83449" in tune_html
for name, doc in [("atlas2d", atlas_html), ("tune2d", tune_html)]:
    assert "http://" not in doc and "https://" not in doc, f"external URL in {name}"

print("[trading-regime-5y] PASS (exact 4-split outsideScope, 83,449-polygon tune2d, 2D counterfactual flips, zero-CDN HTML)")
PY
