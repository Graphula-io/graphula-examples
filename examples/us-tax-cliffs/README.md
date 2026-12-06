# Synthetic U.S. Federal Tax Cliffs & Multi-Period Optimization (`us-tax-cliffs`)

> **Synthetic educational model, not tax advice.** [`us-tax-2024.json`](us-tax-2024.json), [`us-tax-2025.json`](us-tax-2025.json), and [`craneq-parity.json`](craneq-parity.json) are clean-room synthetic rule graphs built to demonstrate exact rational structural geometry using [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula). Nothing in this pack is tax, legal, or financial advice.

## What This Showcase Proves

Tax and benefits formulas mix progressive marginal brackets, phase-out ramps, caps, discrete credits, and statutory eligibility cliffs. Gradient optimizers stall on flat plateaus and step discontinuities, and floating-point grids miss exact threshold boundaries.

Running these three graphs with Graphula proves five exact properties with **zero floats** and **zero grid search**:

1. **Exact cliff and kink detection (`atlas` + `cliffs`):** Sweeping single-filer `salary` across `[0, 400000]` identifies the hard Saver's Credit cliff at `38250` (`total_tax` jumps by `200`), Roth IRA MAGI phase-out bounds at `146000` and `161000`, the Social Security wage-base kink at `168600` (`slope_jump = -0.062`), and the Additional Medicare kink at `200000` (`slope_jump = +0.009`).
2. **Non-convex 1D cliff optimization (`optimize`):** At `salary = 42000`, minimizing `total_tax` subject to `net_cash >= 32600` jumps across the disconnected Saver's Credit cliff to the exact rational optimum `pretax_401k = 3785.23 (exact: 83275/22)`, capturing the `200` credit while keeping `net_cash = 32600`.
3. **Exact 2D convex-polygon geometry & constrained optimization (`atlas2d` + `optimize2d`):** Partitioning `salary in [120000, 220000]` by `pretax_401k in [0, 23000]` produces **9 exact convex polygons** and **10 adjacencies** conserving exact area `2300000000` (with `Form8959` activating above `salary = 200000`). Maximizing `net_cash` subject to `roth_eligibility_tier == full` returns the exact global vertex `(salary = 146000, pretax_401k = 0)` (`net_cash = 110252.5`, `roth_ira_limit = 7000`).
4. **Multi-period schedule diff (`transition`):** Comparing synthetic 2024 vs. 2025 schedules across `salary in [0, 400000]` computes the exact symbolic flip fraction for `roth_eligibility_tier` as **`1/50`** (`8000 / 400000`) alongside the exact maximum `total_tax` divergence.
5. **Three-valued epistemic parity (`craneq-parity.json`):** The IRC section 1015 dual-basis gift fixture partitions `proceeds in [0, 20000]` (`usd_cents`) into the three exact regimes `[0, 8000)` (`proceeds - 8000`), `[8000, 10000]` (`0`), and `(10000, 20000]` (`proceeds - 10000`), while returning explicit `unresolved` on missing `carryover_basis` and `outsideScope` on `basis_mode = special_treatment`.

## Files

- [`us-tax-2024.json`](us-tax-2024.json): Synthetic 2024 federal salary, 401(k), FICA, Roth IRA, Child Tax Credit, and Saver's Credit graph
- [`us-tax-2025.json`](us-tax-2025.json): Synthetic 2025 schedule update for multi-period `transition` analysis
- [`craneq-parity.json`](craneq-parity.json): Dual-basis gift (`usd_cents`) and standard deduction (`usd`) 3-valued parity graph
- [`verify.sh`](verify.sh): Deterministic offline verification suite

## Reproduce Locally

```sh
# 1. Exact 1D regime atlas & cliff map across salary [0, 400000]
graphula atlas examples/us-tax-cliffs/us-tax-2024.json \
  --axis salary --min 0 --max 400000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param pretax_401k=0 \
  --output total_tax --output roth_ira_limit --output net_cash

# 2. Non-convex 1D cliff optimization (jumps the Saver's Credit cliff)
graphula optimize examples/us-tax-cliffs/us-tax-2024.json \
  --axis pretax_401k --min 0 --max 23000 \
  --minimize total_tax --where "net_cash>=32600" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param salary=42000 --output savers_credit_cliff

# 3. Exact 2D constrained polyhedral optimization (salary x pretax_401k)
graphula optimize2d examples/us-tax-cliffs/us-tax-2024.json \
  --axis-x salary --min-x 120000 --max-x 220000 \
  --axis-y pretax_401k --min-y 0 --max-y 23000 \
  --maximize net_cash --where "roth_eligibility_tier==full" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --output roth_ira_limit

# 4. Multi-period 2024 -> 2025 transition diff
graphula transition \
  examples/us-tax-cliffs/us-tax-2024.json \
  examples/us-tax-cliffs/us-tax-2025.json \
  --axis salary --min 0 --max 400000 \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param pretax_401k=0 \
  --output total_tax --output roth_eligibility_tier

# 5. Export zero-CDN interactive 1D curve with cliff and exact optimum markers
mkdir -p out
graphula export-html examples/us-tax-cliffs/us-tax-2024.json \
  --axis pretax_401k --min 0 --max 23000 \
  --minimize total_tax --where "net_cash>=32600" \
  --circumstance filing_status=single --circumstance qualifying_children=0 \
  --param salary=42000 --output total_tax --output net_cash \
  --out out/us_tax_cliff_1d.html

# 6. Run full automated verification suite
sh examples/us-tax-cliffs/verify.sh
```
