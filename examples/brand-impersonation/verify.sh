#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
V1="$DIR/brand-impersonation.json"
V2="$DIR/brand-impersonation-v2.json"
DATA="$DIR/brand-impersonation-labeled.jsonl"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$V1" >/dev/null
"$GRAPHULA_BIN" validate "$V2" >/dev/null

"$GRAPHULA_BIN" calibrate "$V1" \
  --input "$DATA" --compare "$V2" \
  --output verdict --positive impersonation \
  --json > "$TMP/cal.json"

"$GRAPHULA_BIN" tune "$V1" \
  --input "$DATA" --param impersonation_threshold \
  --output verdict --positive impersonation \
  --objective recall --max-fpr 0 \
  --html "$TMP/tune-threshold.html" \
  --json > "$TMP/tune-threshold.json"

"$GRAPHULA_BIN" tune "$V1" \
  --input "$DATA" --param visual_weight \
  --output verdict --positive impersonation \
  --objective f1 \
  --html "$TMP/tune-weight.html" \
  --json > "$TMP/tune-weight.json"

"$GRAPHULA_BIN" tune2d "$V1" \
  --input "$DATA" \
  --param-x impersonation_threshold --param-y visual_weight \
  --output verdict --positive impersonation --objective f1 \
  --html "$TMP/tune2d.html" \
  --json > "$TMP/tune2d.json"

"$GRAPHULA_BIN" explain "$V1" \
  --param visual_similarity=44 --param lexical_similarity=86 --param login_form_score=72 \
  --param domain_age_days=45 --param cert_age_days=12 --param hosting_trust=15 \
  --output composite_risk --output verdict --target "verdict==benign" --step 1 \
  --json > "$TMP/explain-border.json"

"$GRAPHULA_BIN" explain "$V1" \
  --circumstance allowlist_status=verified_owner \
  --param visual_similarity=98 --param lexical_similarity=99 --param login_form_score=95 \
  --output verdict \
  --json > "$TMP/explain-locked.json"

"$GRAPHULA_BIN" transition "$V1" "$V2" \
  --axis visual_similarity --min 0 --max 100 \
  --param lexical_similarity=86 --param login_form_score=72 \
  --param domain_age_days=45 --param cert_age_days=12 --param hosting_trust=15 \
  --output composite_risk --output verdict \
  --json > "$TMP/transition.json"

python3 -I -B - "$DIR" "$GRAPHULA_BIN" "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, subprocess, sys

pack_dir = pathlib.Path(sys.argv[1])
cli_bin = sys.argv[2]
tmp = pathlib.Path(sys.argv[3])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

cal = load("cal.json")
tt = load("tune-threshold.json")
tw = load("tune-weight.json")
t2 = load("tune2d.json")
ex_b = load("explain-border.json")
ex_l = load("explain-locked.json")
tr = load("transition.json")

# 1. Calibrate + branch blame + v1 -> v2 comparison
p = cal["primary"]
assert p["labeled_records"] == 20 and p["determined_records"] == 18, p
assert p["unresolved_records"] == 1 and p["outside_scope_records"] == 1, p
assert (p["binary"]["tp"], p["binary"]["fp"], p["binary"]["tn"], p["binary"]["fn"]) == (8, 1, 9, 0), p["binary"]
assert any(b["branch_id"] == "verdict:impersonation_cut" and b["fp"] == 1 for b in p["branch_blame"])
assert any(e["id"] == "cand-09" and e["margin_class"] == "near_miss" for e in p["error_forensics"])

cmp = cal["comparison"]
gb = cmp["graph_b"]
assert (gb["binary"]["tp"], gb["binary"]["fp"], gb["binary"]["tn"], gb["binary"]["fn"]) == (8, 0, 10, 0), gb["binary"]
assert Fraction(gb["binary"]["f1"]) == Fraction(1)
assert cmp["fixed_ids"] == ["cand-09"] and cmp["regressed_ids"] == []
assert cmp["fp_delta"] == -1 and cmp["fn_delta"] == 0

# 2. 1D threshold Pareto wall vs 1D visual_weight breakthrough
assert tt["best"]["interval"] == "(64.75, 67.6]", tt["best"]
assert Fraction(tt["best"]["fpr"]) == Fraction(0) and Fraction(tt["best"]["recall"]) == Fraction(7, 8)
assert len(tt["pareto_frontier"]) == 2

assert tw["best"]["interval"] == "(16300/231, 100]", tw["best"]
assert Fraction(tw["best"]["witness"]) == Fraction(19700, 231)
assert Fraction(tw["best"]["f1"]) == Fraction(1)
assert tw["best"]["left_flip_ids"] == ["cand-09"]

# 3. Exact 2D joint tuning & direct CLI eval parity on returned centroid witness
assert Fraction(t2["total_area"]) == Fraction(7500)
assert t2["separating_lines_count"] == 11 and t2["cells_count"] == 22 and len(t2["cells"]) == 22
assert sum((Fraction(c["area"]) for c in t2["cells"]), Fraction(0)) == Fraction(7500)
assert sum((Fraction(c["area_fraction"]) for c in t2["cells"]), Fraction(0)) == Fraction(1)

best = t2["best"]
assert (best["tp"], best["fp"], best["tn"], best["fn"], best["unresolved"], best["outside_scope"]) == (8, 0, 10, 0, 1, 1)
assert Fraction(best["f1"]) == Fraction(1)
assert Fraction(t2["optimal_area_fraction"]) == Fraction(5329, 136125)
assert t2["optimal_cells_count"] == 1

wx, wy = best["witness"]["x"], best["witness"]["y"]
tp = fp = tn = fn = unr = oos = 0
for line in (pack_dir / "brand-impersonation-labeled.jsonl").read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    rec = json.loads(line)
    cmd = [cli_bin, "eval", str(pack_dir / "brand-impersonation.json"), "--output", "verdict", "--json"]
    for ck, cv in rec.get("circumstances", {}).items():
        cmd.extend(["--circumstance", f"{ck}={cv}"])
    for pk, pv in rec.get("params", {}).items():
        cmd.extend(["--param", f"{pk}={'null' if pv is None else pv}"])
    cmd.extend(["--param", f"impersonation_threshold={wx}", "--param", f"visual_weight={wy}"])
    ev = json.loads(subprocess.check_output(cmd, text=True, encoding="utf-8"))
    out = ev["outputs"]["verdict"]
    truth_pos = rec["expected"]["verdict"] == "impersonation"
    if out["status"] == "determined":
        pred_pos = out["sym"] == "impersonation"
        if truth_pos and pred_pos:
            tp += 1
        elif not truth_pos and pred_pos:
            fp += 1
        elif not truth_pos and not pred_pos:
            tn += 1
        else:
            fn += 1
    elif out["status"] == "unresolved":
        unr += 1
    elif out["status"] == "outsideScope":
        oos += 1
assert (tp, fp, tn, fn, unr, oos) == (8, 0, 10, 0, 1, 1), (tp, fp, tn, fn, unr, oos)

# 4. Explain cards & v1 -> v2 continuous transition
assert ex_b["stability"] == "borderline"
assert ex_b["recommendation"]["axis"] == "lexical_similarity", ex_b["recommendation"]
assert ex_b["recommendation"]["actionable_target"] == "3", ex_b["recommendation"]
assert ex_l["stability"] == "locked_by_override"
assert Fraction(tr["sym_flip_fractions"]["verdict"]) > 0

# 5. Zero-CDN interactive HTML exports
for fname in ("tune-threshold.html", "tune-weight.html", "tune2d.html"):
    html = (tmp / fname).read_text(encoding="utf-8")
    assert "<svg" in html and "brand-impersonation-v1-synthetic" in html, fname
    assert "http://" not in html and "https://" not in html, fname
assert "<polygon" in (tmp / "tune2d.html").read_text(encoding="utf-8")

print("[brand-impersonation] PASS (calibrate, Pareto wall, weight tune, 22-polygon tune2d, explain, zero-CDN HTML)")
PY

# Discriminating negative checks: raw float in JSONL, --max-cells overflow, infeasible 2D constraints
printf '{"id":"bad","params":{"visual_similarity":75.5},"expected":{"verdict":"impersonation"}}\n' > "$TMP/bad.jsonl"
if "$GRAPHULA_BIN" calibrate "$V1" --input "$TMP/bad.jsonl" --output verdict >"$TMP/bad_float.out" 2>"$TMP/bad_float.err"; then
  echo "FAIL: calibrate accepted floating-point JSONL literal" >&2
  exit 1
fi
if ! grep -qi "floating-point" "$TMP/bad_float.err"; then
  echo "FAIL: expected floating-point diagnostic, got: $(cat "$TMP/bad_float.err")" >&2
  exit 1
fi

if "$GRAPHULA_BIN" tune2d "$V1" --input "$DATA" \
  --param-x impersonation_threshold --param-y visual_weight \
  --max-cells 5 --output verdict --positive impersonation >"$TMP/max_cells.out" 2>"$TMP/max_cells.err"; then
  echo "FAIL: tune2d accepted --max-cells 5 instead of failing closed" >&2
  exit 1
fi
if ! grep -qi "cell limit" "$TMP/max_cells.err"; then
  echo "FAIL: expected cell limit diagnostic, got: $(cat "$TMP/max_cells.err")" >&2
  exit 1
fi

set +e
"$GRAPHULA_BIN" tune2d "$V1" --input "$DATA" \
  --param-x impersonation_threshold --param-y visual_weight \
  --min-y 0 --max-y 30 --output verdict --positive impersonation \
  --max-fpr 0 --min-recall 1 >/dev/null 2>&1
INFEAS_RC=$?
set -e
if [ "$INFEAS_RC" -ne 2 ]; then
  echo "FAIL: expected infeasible tune2d exit code 2, got $INFEAS_RC" >&2
  exit 1
fi
