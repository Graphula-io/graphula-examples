#!/bin/sh
set -eu

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
GRAPHULA_BIN="${GRAPHULA_BIN:-graphula}"
TAX24="$DIR/us-tax-2024.json"
TAX25="$DIR/us-tax-2025.json"
PARITY="$DIR/craneq-parity.json"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

"$GRAPHULA_BIN" validate "$TAX24" >/dev/null
"$GRAPHULA_BIN" validate "$TAX25" >/dev/null
"$GRAPHULA_BIN" validate "$PARITY" >/dev/null

"$GRAPHULA_BIN" atlas "$TAX24" \
  --axis salary --min 0 --max 400000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param pretax_401k=0 \
  --output total_tax --output roth_ira_limit --output net_cash \
  --json > "$TMP/tax_atlas.json"

"$GRAPHULA_BIN" cliffs "$TAX24" \
  --axis salary --min 0 --max 400000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param pretax_401k=0 --at 160000 \
  --output total_tax --output roth_ira_limit \
  --json > "$TMP/tax_cliffs.json"

"$GRAPHULA_BIN" diff "$TAX24" \
  --axis salary --min 0 --max 400000 \
  --a-circumstance filing_status=single --a-circumstance qualifying_children=0 \
  --a-param salary=165000 --a-param pretax_401k=0 \
  --b-circumstance filing_status=married_joint --b-circumstance qualifying_children=1 \
  --b-param salary=250000 --b-param pretax_401k=23000 \
  --output total_tax --output roth_ira_limit --output net_cash \
  --json > "$TMP/tax_diff.json"

"$GRAPHULA_BIN" atlas2d "$TAX24" \
  --axis-x salary --min-x 120000 --max-x 220000 \
  --axis-y pretax_401k --min-y 0 --max-y 23000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --output total_tax --output roth_eligibility_tier --output required_forms \
  --json > "$TMP/tax_2d.json"

"$GRAPHULA_BIN" optimize "$TAX24" \
  --axis pretax_401k --min 0 --max 23000 \
  --minimize total_tax --where "net_cash>=32600" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param salary=42000 --output savers_credit_cliff \
  --json > "$TMP/opt_cliff.json"

"$GRAPHULA_BIN" optimize "$TAX24" \
  --axis pretax_401k --min 0 --max 23000 \
  --maximize net_cash --where "roth_eligibility_tier==full" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param salary=155000 --output roth_ira_limit \
  --json > "$TMP/opt_roth.json"

"$GRAPHULA_BIN" optimize2d "$TAX24" \
  --axis-x salary --min-x 120000 --max-x 220000 \
  --axis-y pretax_401k --min-y 0 --max-y 23000 \
  --maximize net_cash --where "roth_eligibility_tier==full" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --output roth_ira_limit \
  --json > "$TMP/opt_2d.json"

"$GRAPHULA_BIN" transition "$TAX24" "$TAX25" \
  --axis salary --min 0 --max 400000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param pretax_401k=0 \
  --output total_tax --output roth_eligibility_tier \
  --json > "$TMP/trans_tax.json"

"$GRAPHULA_BIN" atlas "$PARITY" \
  --axis proceeds --min 0 --max 20000 \
  --circumstance basis_mode=outright_gift \
  --param carryover_basis=10000 --param gift_fmv=8000 \
  --output realized_gain_loss \
  --json > "$TMP/parity_atlas.json"

"$GRAPHULA_BIN" eval "$PARITY" \
  --circumstance basis_mode=outright_gift \
  --param carryover_basis=missing --param gift_fmv=8000 --param proceeds=9000 \
  --output realized_gain_loss \
  --json > "$TMP/parity_unres.json"

"$GRAPHULA_BIN" eval "$PARITY" \
  --circumstance basis_mode=special_treatment \
  --param proceeds=9000 \
  --output realized_gain_loss \
  --json > "$TMP/parity_scope.json"

"$GRAPHULA_BIN" eval "$PARITY" \
  --circumstance deduction_case=ordinary --circumstance filing_category=joint_return \
  --param additional_deduction=1550 \
  --output basic_standard_deduction_2024 --output standard_deduction_2024 \
  --json > "$TMP/parity_sec63.json"

"$GRAPHULA_BIN" export-html "$TAX24" \
  --axis pretax_401k --min 0 --max 23000 \
  --minimize total_tax --where "net_cash>=32600" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param salary=42000 --output total_tax --output net_cash \
  --out "$TMP/tax_1d.html"

python3 -I -B - "$TMP" <<'PY'
from fractions import Fraction
import json, pathlib, sys

tmp = pathlib.Path(sys.argv[1])
load = lambda name: json.loads((tmp / name).read_text(encoding="utf-8"))

tax_atlas = load("tax_atlas.json")
tax_cliffs = load("tax_cliffs.json")
tax_diff = load("tax_diff.json")
tax_2d = load("tax_2d.json")
opt_cliff = load("opt_cliff.json")
opt_roth = load("opt_roth.json")
opt_2d = load("opt_2d.json")
trans_tax = load("trans_tax.json")
parity_atlas = load("parity_atlas.json")
parity_unres = load("parity_unres.json")
parity_scope = load("parity_scope.json")
parity_sec63 = load("parity_sec63.json")
html_1d = (tmp / "tax_1d.html").read_text(encoding="utf-8")

# 1. Exact cliffs & kinks across salary [0, 400000]
boundaries = {b["at"]: b for b in tax_atlas["boundaries"]}
assert boundaries["38250"]["kind"] == "cliff" and boundaries["38250"]["value_jumps"]["total_tax"] == "200"
assert boundaries["146000"]["kind"] == "kink" and boundaries["146000"]["slope_jumps"]["roth_ira_limit"] == "-7/15"
assert boundaries["161000"]["kind"] == "kink" and boundaries["161000"]["slope_jumps"]["roth_ira_limit"] == "7/15"
assert boundaries["168600"]["kind"] == "kink" and boundaries["168600"]["slope_jumps"]["total_tax"] == "-0.062"
assert boundaries["200000"]["slope_jumps"]["total_tax"] == "0.009"

# 2. Cliff proximity & counterfactual scenario diff
prox = tax_cliffs["proximity"]
assert prox["nearest_lower"]["distance"] == "14000" and prox["nearest_upper"]["distance"] == "1000", prox
assert tax_diff["a"]["outputs"]["roth_ira_limit"]["value"] == "0"
assert tax_diff["b"]["outputs"]["roth_ira_limit"]["value"] == "7000"
assert tax_diff["output_deltas"]["roth_ira_limit"] == "7000"

# 3. 2D exact area conservation & Form8959 activation strictly above salary = 200000
tax_area = sum((Fraction(r["area"]) for r in tax_2d["regimes"]), Fraction(0))
assert tax_area == Fraction(tax_2d["total_area"]) == Fraction(100000 * 23000), tax_area
assert len(tax_2d["regimes"]) == 9 and len(tax_2d["adjacencies"]) == 10
assert all(
    ("Form8959" in r["outputs"]["required_forms"]["formula"]["tags"]) == (Fraction(r["witness"]["x"]) > 200000)
    for r in tax_2d["regimes"]
), tax_2d["regimes"]

# 4. 1D non-convex cliff optimization + Roth eligibility + 2D global vertex optimum
assert opt_cliff["best"]["attained"] is True
assert Fraction(opt_cliff["best"]["optimal_at"]) == Fraction(83275, 22), opt_cliff["best"]
assert opt_cliff["best"]["outputs"]["savers_credit_cliff"]["value"] == "200"
assert opt_cliff["best"]["outputs"]["net_cash"]["value"] == "32600"

assert opt_roth["best"]["attained"] is True and opt_roth["best"]["optimal_at"] == "9000"
assert opt_roth["best"]["outputs"]["roth_ira_limit"]["value"] == "7000"

assert opt_2d["best"]["attained"] is True
assert opt_2d["best"]["optimal_at"] == {"x": "146000", "y": "0"}, opt_2d["best"]
assert opt_2d["best"]["objective_value"] == "110252.5"
assert opt_2d["best"]["outputs"]["roth_ira_limit"]["value"] == "7000"

# 5. Multi-period 2024 -> 2025 transition diff
assert Fraction(trans_tax["sym_flip_fractions"]["roth_eligibility_tier"]) == Fraction(1, 50), trans_tax
assert Fraction(trans_tax["max_numeric_divergences"]["total_tax"]["abs_delta"]) > 0

# 6. Dual-basis gift 3-regime & 3-valued epistemic parity
notations = [r["interval"]["notation"] for r in parity_atlas["regimes"]]
assert notations == ["[0, 8000)", "[8000, 10000]", "(10000, 20000]"], notations
assert [r["outputs"]["realized_gain_loss"]["formula"]["expr"] for r in parity_atlas["regimes"]] == [
    "proceeds - 8000",
    "0",
    "proceeds - 10000",
]
assert parity_unres["outputs"]["realized_gain_loss"]["status"] == "unresolved"
assert parity_unres["outputs"]["realized_gain_loss"]["missing"] == "carryover basis"
assert parity_scope["outputs"]["realized_gain_loss"]["status"] == "outsideScope"
assert parity_sec63["outputs"]["basic_standard_deduction_2024"]["value"] == "29200"
assert parity_sec63["outputs"]["standard_deduction_2024"]["value"] == "30750"

# 7. Zero-CDN interactive HTML curve with cliff and exact optimum markers
assert "<!DOCTYPE html>" in html_1d and "<svg" in html_1d
assert "Exact Optimum" in html_1d and "CLIFF @" in html_1d and "<circle" in html_1d
assert "http://" not in html_1d and "https://" not in html_1d

print("[us-tax-cliffs] PASS (cliffs, 1D/2D non-convex optimize, 2024->2025 transition, 3-valued parity, zero-CDN HTML)")
PY

# Discriminating negative check: infeasible net_cash constraint must exit 2
set +e
"$GRAPHULA_BIN" optimize "$TAX24" \
  --axis pretax_401k --min 0 --max 23000 \
  --minimize total_tax --where "net_cash>=100000" \
  --param salary=42000 >/dev/null 2>&1
RC_INFEAS=$?
set -e
if [ "$RC_INFEAS" -ne 2 ]; then
  echo "FAIL: expected exit code 2 for infeasible optimize, got $RC_INFEAS" >&2
  exit 1
fi
