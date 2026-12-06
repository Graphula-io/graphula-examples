# Synthetic Derived-Tag Categorization & Weighted Counterfactual Flips (`derived-categorization`)

> **Synthetic data only.** [`derived-categorization.json`](derived-categorization.json) is a compact, domain-agnostic synthetic rule graph demonstrating derived tag sets (`Set`), priority overrides (`first_match`), cone-of-influence pruning, and exact 1D/2D weighted-L1 counterfactual flips with [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula).

## What This Showcase Proves

Compact rule graphs frequently combine numeric risk scores with derived boolean/tag sets (`set_union`, `tag_if`, `has_tag`) and high-priority policy overrides (`allowlist`, `blocklist`).

Running [`derived-categorization.json`](derived-categorization.json) with Graphula proves four exact properties with **zero floats** and **zero grid search**:

1. **Typed `Sym`/`Set` discretization & scenario diff (`atlas` + `diff`):** Sweeping `anomaly_score in [0, 100]` tracks exact `label_flip` boundaries and `tag_flips` deltas across `composite_risk`, `derived_tags`, and `verdict` (`escalation_required` added at `740/13`, `high_anomaly` added at `70`). At `anomaly_score=65, trust_score=20`, diffing a benign context (`has_credential_prompt=false, entity_age_days=30`) against a newly observed credential prompt (`has_credential_prompt=true, entity_age_days=5`) proves `verdict` flips `review -> block` and adds `escalation_required` to `derived_tags`.
2. **Cone-of-influence override pruning (`atlas`):** Under `override_policy=blocklist`, Graphula prunes unreachable dependencies and proves a single flat `verdict == "block"` regime even when `entity_age_days=missing`.
3. **Exact 2D convex-polygon partitioning (`atlas2d`):** Partitioning `(anomaly_score, trust_score)` over `[0, 100] x [0, 100]` conserves exact area **`10000`** with exact adjacency edges between decision regions.
4. **Exact 1D & 2D weighted-L1 counterfactual flips (`flip` + `flip2d`):** Starting at `(anomaly_score=75, trust_score=20)` targeting `verdict == "allow"`:
   - 1D exact flip along `anomaly_score`: **`delta = -135/13`** (snapping cleanly to `64.61` under `--step 0.01`).
   - 2D unit weights (`1:1`): cheapest path moves only `anomaly_score` (`delta_x = -135/13, delta_y = 0`; verified integer `--step 1` target `(64, 20)`).
   - 2D asymmetric weights (`3:1`, making `anomaly_score` 3x costlier to change): solver switches axes automatically to **`delta_x = 0, delta_y = 135/7`**.

## Files

- [`derived-categorization.json`](derived-categorization.json): Clean-room 3-signal, 4-circumstance policy categorization graph with derived tag sets
- [`verify.sh`](verify.sh): Deterministic offline verification suite

## Reproduce Locally

```sh
# 1. Exact 1D atlas with derived tags & label flips
graphula atlas examples/derived-categorization/derived-categorization.json \
  --axis anomaly_score --min 0 --max 100 \
  --circumstance has_credential_prompt=true \
  --param trust_score=20 --param entity_age_days=5 \
  --output composite_risk --output derived_tags --output verdict

# 2. Prove cone-of-influence pruning even with missing entity_age_days
graphula atlas examples/derived-categorization/derived-categorization.json \
  --axis anomaly_score --min 0 --max 100 \
  --circumstance override_policy=blocklist \
  --param entity_age_days=missing --output verdict

# 3. Exact 2D weighted-L1 counterfactual flips (unit 1:1 vs weighted 3:1)
graphula flip2d examples/derived-categorization/derived-categorization.json \
  --axis-x anomaly_score --min-x 0 --max-x 100 --at-x 75 \
  --axis-y trust_score --min-y 0 --max-y 100 --at-y 20 \
  --weight-x 1 --weight-y 1 --step 1 \
  --target "verdict==allow" --output composite_risk

graphula flip2d examples/derived-categorization/derived-categorization.json \
  --axis-x anomaly_score --min-x 0 --max-x 100 --at-x 75 \
  --axis-y trust_score --min-y 0 --max-y 100 --at-y 20 \
  --weight-x 3 --weight-y 1 \
  --target "verdict==allow" --output composite_risk

# 4. Export zero-CDN interactive 2D convex-polygon explorer
mkdir -p out
graphula export-html examples/derived-categorization/derived-categorization.json \
  --axis-x anomaly_score --min-x 0 --max-x 100 \
  --axis-y trust_score --min-y 0 --max-y 100 \
  --output verdict --output derived_tags \
  --out out/derived_categorization_2d.html

# 5. Run full automated verification suite
sh examples/derived-categorization/verify.sh
```
