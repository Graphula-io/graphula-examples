# Synthetic Brand-Impersonation Detection & 2D Exact Tuning (`brand-impersonation`)

> **Synthetic data only.** [`brand-impersonation.json`](brand-impersonation.json), [`brand-impersonation-v2.json`](brand-impersonation-v2.json), and [`brand-impersonation-labeled.jsonl`](brand-impersonation-labeled.jsonl) contain 20 fictional synthetic candidate records (`cand-01` through `cand-20`). No real domains, brands, or customer telemetry are included.

## What This Showcase Proves

Rule-based brand-lookalike detectors often hit a wall when teams tune only a single alert threshold on a grid: raising the cutoff to eliminate a false alarm silently drops recall on real attacks.

Running this pack with [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula) proves four exact results with **zero floats** and **zero grid search**:

1. **Ground-truth calibration, branch blame & error forensics (`calibrate`):** On the 20 synthetic labeled candidates, v1 evaluates **18 determined** rows (`TP=8, FP=1, TN=9, FN=0`, `Precision=88.89%`, `Recall=100%`, `FPR=10%`, `F1=94.12%`) while preserving `cand-19` as `unresolved` and `cand-20` as `outsideScope`. Branch blame pinpoints `verdict:impersonation_cut` as the sole false-positive verdict branch and classifies `cand-09` as a `near_miss`.
2. **Proving a threshold Pareto wall vs. breaking it via continuous weight tuning (`tune`):**
   - Sweeping `impersonation_threshold in [20, 95]` proves a 2-point Pareto wall: achieving `FPR = 0%` on `(64.75, 67.6]` drops `Recall` to `7/8` (`87.5%`).
   - Sweeping the feature blend weight `visual_weight in [0, 100]` breaks the wall completely, proving exact `F1 = 1` (`TP=8, FP=0, TN=10, FN=0`) across the entire wide interval `(16300/231, 100]` (`> 70.56%`, safety width `29.44`, centered witness `19700/231`).
3. **Exact 2D joint tuning (`tune2d`):** Partitioning the continuous `(impersonation_threshold, visual_weight)` plane (`[20, 95] x [0, 100]`, total area `7500`) yields **11 separating lines** and **22 exact convex polygons**. Only **1 polygon** achieves `F1 = 1` (`optimal_area_fraction = 5329/136125`, `3.91%` of the plane), with exact rational centroid witness verified against every labeled row via `graphula eval`.
4. **Plain-English decision cards & rollout verification (`explain` + `calibrate --compare`):** `explain` flags `cand-09` as `borderline` with a verified `--step 1` flip recommendation and proves `allowlist_status=verified_owner` is `locked_by_override`. Comparing v1 against v2 (`visual_weight = 85`) proves `fixed_ids = ["cand-09"]` with zero regressions.

## Files

- [`brand-impersonation.json`](brand-impersonation.json): v1 6-signal rule graph (`visual_weight = 50`)
- [`brand-impersonation-v2.json`](brand-impersonation-v2.json): v2 updated graph applying `visual_weight = 85`
- [`brand-impersonation-labeled.jsonl`](brand-impersonation-labeled.jsonl): 20 labeled synthetic candidate records (including `unresolved` and `outsideScope` cases)
- [`verify.sh`](verify.sh): Deterministic offline verification suite

## Reproduce Locally

```sh
# 1. Calibrate v1 and diff against v2 on the labeled corpus
graphula calibrate examples/brand-impersonation/brand-impersonation.json \
  --compare examples/brand-impersonation/brand-impersonation-v2.json \
  --input examples/brand-impersonation/brand-impersonation-labeled.jsonl \
  --output verdict --positive impersonation

# 2. Prove the threshold Pareto wall (1D tune on impersonation_threshold)
mkdir -p out
graphula tune examples/brand-impersonation/brand-impersonation.json \
  --input examples/brand-impersonation/brand-impersonation-labeled.jsonl \
  --param impersonation_threshold --output verdict --positive impersonation \
  --objective recall --max-fpr 0 --html out/brand_tune_threshold.html

# 3. Break the Pareto wall by sweeping visual_weight continuously
graphula tune examples/brand-impersonation/brand-impersonation.json \
  --input examples/brand-impersonation/brand-impersonation-labeled.jsonl \
  --param visual_weight --output verdict --positive impersonation \
  --objective f1 --html out/brand_tune_weight.html

# 4. Exact 2D joint optimization over (impersonation_threshold, visual_weight)
graphula tune2d examples/brand-impersonation/brand-impersonation.json \
  --input examples/brand-impersonation/brand-impersonation-labeled.jsonl \
  --param-x impersonation_threshold --param-y visual_weight \
  --output verdict --positive impersonation --objective f1 \
  --html out/brand_tune2d.html

# 5. Plain-English explain card for borderline false alarm cand-09
graphula explain examples/brand-impersonation/brand-impersonation.json \
  --param visual_similarity=44 --param lexical_similarity=86 --param login_form_score=72 \
  --param domain_age_days=45 --param cert_age_days=12 --param hosting_trust=15 \
  --output composite_risk --output verdict --target "verdict==benign" --step 1

# 6. Run full automated verification suite
sh examples/brand-impersonation/verify.sh
```
