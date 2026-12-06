# Synthetic 8-Signal Web Categorization & Policy Rollout (`web-categorization`)

> **Synthetic data only.** [`web-categorization.json`](web-categorization.json), [`web-categorization-v2.json`](web-categorization-v2.json), and [`web-categorization-sample.jsonl`](web-categorization-sample.jsonl) contain fictional URL feature vectors (`12` synthetic rows). No real websites, telemetry, or customer policies are included.

## What This Showcase Proves

Web filtering and content-categorization policies combine multiple numeric signals (lexical entropy, domain age, brand similarity, link ratios, commerce/editorial cues, script obfuscation, reputation) with discrete overrides and explicit refusal states (`unresolved`, `outsideScope`).

Running this pack with [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula) proves four exact properties with **zero floats** and **zero grid search**:

1. **Multi-axis sensitivity ranking & override pruning (`rank-axes`):** On a borderline URL feature vector (`lexical_entropy=60, domain_age_days=10, brand_similarity=60, script_obfuscation=35, reputation_score=20`), Graphula sweeps all **8 numeric signals** simultaneously and ranks them by exact normalized distance to the nearest verdict flip. Under `--circumstance policy_override=blocklist`, cone-of-influence pruning collapses all 8 axes to `1` flat regime (`pruned_zero_influence = true`).
2. **Exact 2D counterfactual flips with verified discrete steps (`flip2d --step 1`):** Computes both the exact continuous weighted-L1 boundary across `brand_similarity x reputation_score` to reach `action == "allow"` and the nearest verified integer step (`--step 1`).
3. **Pre-rollout continuous policy diff (`transition`):** Comparing v1 against v2 (tightened brand-impersonation and warn cutoffs) across `brand_similarity in [0, 100]` computes the exact rational flip fractions: `content_category` flips on **`1/10`** (`[55, 65)`), while `action` flips on **`23/140`** (both `[0, 45/7)` `allow -> warn` and `[55, 65)` `warn -> block`).
4. **Deterministic batch corpus migration audit (`batch --compare`):** Evaluates all 12 synthetic JSONL records against v1 and v2, producing exact migration counts (`warn -> block: 1`, `allow -> warn: 1`), preserving `unresolved: 1` and `outsideScope: 1`, and rejecting floating-point JSONL literals fail-closed.

## Files

- [`web-categorization.json`](web-categorization.json): v1 8-signal, 4-circumstance categorization graph
- [`web-categorization-v2.json`](web-categorization-v2.json): v2 policy update with tightened brand and warn cutoffs
- [`web-categorization-sample.jsonl`](web-categorization-sample.jsonl): 12 synthetic URL feature records (including missing-signal and unsupported-scheme rows)
- [`verify.sh`](verify.sh): Deterministic offline verification suite

## Reproduce Locally

```sh
# 1. Rank all 8 numeric signals by distance to nearest category/action flip
graphula rank-axes examples/web-categorization/web-categorization.json \
  --param lexical_entropy=60 --param domain_age_days=10 --param brand_similarity=60 \
  --param script_obfuscation=35 --param reputation_score=20 \
  --output risk_score --output content_category --output action

# 2. Prove cone-of-influence pruning across all 8 signals under blocklist override
graphula rank-axes examples/web-categorization/web-categorization.json \
  --circumstance policy_override=blocklist --output action

# 3. Exact 2D counterfactual flip to action == "allow" with verified integer step
graphula flip2d examples/web-categorization/web-categorization.json \
  --axis-x brand_similarity --min-x 0 --max-x 100 --at-x 60 \
  --axis-y reputation_score --min-y 0 --max-y 100 --at-y 20 \
  --param lexical_entropy=60 --param domain_age_days=10 --param script_obfuscation=35 \
  --step 1 --target "action==allow" --output action --output content_category

# 4. Pre-rollout v1 -> v2 continuous transition + batch migration matrix
graphula transition \
  examples/web-categorization/web-categorization.json \
  examples/web-categorization/web-categorization-v2.json \
  --axis brand_similarity --min 0 --max 100 \
  --param lexical_entropy=60 --param domain_age_days=10 \
  --param script_obfuscation=35 --param reputation_score=20 \
  --output risk_score --output content_category --output action

graphula batch examples/web-categorization/web-categorization.json \
  --input examples/web-categorization/web-categorization-sample.jsonl \
  --compare examples/web-categorization/web-categorization-v2.json \
  --output risk_score --output content_category --output action

# 5. Export interactive zero-CDN 2D decision map with counterfactual arrow
mkdir -p out
graphula export-html examples/web-categorization/web-categorization.json \
  --axis-x brand_similarity --min-x 0 --max-x 100 \
  --axis-y reputation_score --min-y 0 --max-y 100 \
  --param lexical_entropy=60 --param domain_age_days=10 --param script_obfuscation=35 \
  --flip-at-x 60 --flip-at-y 20 --target "action==allow" --step 1 \
  --output action --output content_category \
  --out out/web_categorization_2d_flip.html

# 6. Run full automated verification suite
sh examples/web-categorization/verify.sh
```
