#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
V1="$DIR/web-categorization.json"
V2="$DIR/web-categorization-v2.json"
SAMPLE="$DIR/web-categorization-sample.jsonl"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$V1" >/dev/null
"$GRAPHULA_BIN" validate "$V2" >/dev/null

"$GRAPHULA_BIN" rank-axes "$V1" \
  --param lexical_entropy=60 --param domain_age_days=10 --param brand_similarity=60 \
  --param script_obfuscation=35 --param reputation_score=20 \
  --output risk_score --output content_category --output action \
  --json > "$TMP/rank_web.json"

"$GRAPHULA_BIN" rank-axes "$V1" \
  --circumstance policy_override=blocklist \
  --output action \
  --json > "$TMP/rank_pruned.json"

"$GRAPHULA_BIN" flip2d "$V1" \
  --axis-x brand_similarity --min-x 0 --max-x 100 --at-x 60 \
  --axis-y reputation_score --min-y 0 --max-y 100 --at-y 20 \
  --param lexical_entropy=60 --param domain_age_days=10 --param script_obfuscation=35 \
  --step 1 --target "action==allow" --output action --output content_category \
  --json > "$TMP/flip2d.json"

"$GRAPHULA_BIN" batch "$V1" \
  --input "$SAMPLE" --compare "$V2" \
  --output risk_score --output content_category --output action \
  --json > "$TMP/batch_cmp.json"

"$GRAPHULA_BIN" transition "$V1" "$V2" \
  --axis brand_similarity --min 0 --max 100 \
  --param lexical_entropy=60 --param domain_age_days=10 \
  --param script_obfuscation=35 --param reputation_score=20 \
  --output risk_score --output content_category --output action \
  --json > "$TMP/trans_web.json"

"$GRAPHULA_BIN" export-html "$V1" \
  --axis-x brand_similarity --min-x 0 --max-x 100 \
  --axis-y reputation_score --min-y 0 --max-y 100 \
  --param lexical_entropy=60 --param domain_age_days=10 --param script_obfuscation=35 \
  --flip-at-x 60 --flip-at-y 20 --target "action==allow" --step 1 \
  --output action --output content_category \
  --out "$TMP/web_flip.html"

python3 -I -B - "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, sys

tmp = pathlib.Path(sys.argv[1])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

rank_web = load("rank_web.json")
rank_pruned = load("rank_pruned.json")
flip2d = load("flip2d.json")
batch_cmp = load("batch_cmp.json")
trans_web = load("trans_web.json")
html_flip = (tmp / "web_flip.html").read_text(encoding="utf-8")

# 1. 8-signal rank-axes + complete blocklist override pruning
assert len(rank_web["axes"]) == 8
assert rank_web["axes"][0]["nearest_label_flip"] is not None
assert len(rank_pruned["axes"]) == 8
assert all(a["pruned_zero_influence"] and a["regimes_count"] == 1 for a in rank_pruned["axes"])

# 2. Exact 2D counterfactual flip with verified integer --step 1
assert flip2d["already_satisfied"] is False
assert Fraction(flip2d["best"]["delta_x"]) == Fraction(-375, 7), flip2d["best"]
assert flip2d["best"]["delta_y"] == "0", flip2d["best"]
assert flip2d["best"]["target_at"] == {"x": "45/7", "y": "20"}, flip2d["best"]
assert flip2d["best"]["actionable"] is not None
assert flip2d["best"]["actionable"]["target_at"] == {"x": "6", "y": "20"}, flip2d["best"]
assert flip2d["best"]["actionable"]["outputs"]["action"]["sym"] == "allow", flip2d["best"]

# 3. Deterministic batch corpus audit + migration matrix + 3-valued counts
assert batch_cmp["total_records"] == 12
assert batch_cmp["drifted_records"] == 4, batch_cmp
assert batch_cmp["transition_matrix"]["action"]["warn -> block"] == 1
assert batch_cmp["transition_matrix"]["action"]["allow -> warn"] == 1
assert batch_cmp["status_counts"]["action"]["unresolved"] == 1
assert batch_cmp["status_counts"]["action"]["outsideScope"] == 1

# 4. Exact continuous v1 -> v2 policy transition flip fractions
assert Fraction(trans_web["sym_flip_fractions"]["content_category"]) == Fraction(1, 10), trans_web
assert Fraction(trans_web["sym_flip_fractions"]["action"]) == Fraction(23, 140), trans_web

# 5. Zero-CDN interactive 2D HTML map with counterfactual flip arrow
assert "<!DOCTYPE html>" in html_flip and "<svg" in html_flip and "<polygon" in html_flip
assert "Exact 2D Counterfactual Flip" in html_flip
assert 'marker-end="url(#arrow)"' in html_flip
assert "Verified step (1):" in html_flip
assert "http://" not in html_flip and "https://" not in html_flip

print("[web-categorization] PASS (8-signal rank-axes, blocklist pruning, flip2d, batch migration, transition, zero-CDN HTML)")
PY

# Discriminating negative check: floating-point batch JSONL must fail closed
printf '{"id":"bad-float","params":{"brand_similarity":60.5}}\n' > "$TMP/bad_batch.jsonl"
if "$GRAPHULA_BIN" batch "$V1" --input "$TMP/bad_batch.jsonl" >"$TMP/bad_batch.out" 2>"$TMP/bad_batch.err"; then
  echo "FAIL: floating-point batch JSONL literal was unexpectedly accepted" >&2
  exit 1
fi
if ! grep -qi "floating-point" "$TMP/bad_batch.err"; then
  echo "FAIL: expected floating-point diagnostic, got: $(cat "$TMP/bad_batch.err")" >&2
  exit 1
fi
