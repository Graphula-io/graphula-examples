# Graphula Examples

Clean-room synthetic domain packs, CLI walkthroughs, and reproducible showcases built on [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula).

This repository keeps `Graphula-io/graphula` core focused on the exact rational geometry engine while giving community contributors and users a dedicated home for domain packs, calibration demos, and counterfactual walkthroughs.

## Examples

| Pack | Domain & Concepts Demonstrated | Entrypoint |
|---|---|---|
| [`us-tax-cliffs`](examples/us-tax-cliffs/) | Synthetic 2024/2025 U.S. federal tax schedules & IRC dual-basis parity: hard Saver's Credit cliff jump, 1D/2D non-convex constrained optimization, 9-polygon `atlas2d`, multi-period `transition` (`1/50` Roth flip fraction), and 3-valued `unresolved`/`outsideScope` outcomes | [`examples/us-tax-cliffs/README.md`](examples/us-tax-cliffs/README.md) |
| [`brand-impersonation`](examples/brand-impersonation/) | Synthetic 6-signal brand-lookalike detector: ground-truth `calibrate` with branch blame & error forensics, proving a 1D threshold Pareto wall vs. breaking it via continuous `visual_weight` tuning (`F1 = 1`), exact 22-polygon `tune2d`, and plain-English `explain` cards | [`examples/brand-impersonation/README.md`](examples/brand-impersonation/README.md) |
| [`web-categorization`](examples/web-categorization/) | Synthetic 8-signal URL & content categorization: multi-axis `rank-axes`, complete blocklist cone-of-influence pruning, 2D verified-step counterfactual `flip2d`, deterministic `batch --compare` migration matrix, and continuous v1->v2 `transition` | [`examples/web-categorization/README.md`](examples/web-categorization/README.md) |
| [`derived-categorization`](examples/derived-categorization/) | Compact clean-room policy graph with derived tag sets (`set_union`/`tag_if`), priority `first_match` override pruning, exact 2D convex-polygon `atlas2d`, and 1D/2D weighted-L1 counterfactual `flip`/`flip2d` | [`examples/derived-categorization/README.md`](examples/derived-categorization/README.md) |
| [`trading-regime-5y`](examples/trading-regime-5y/) | 5-year synthetic multi-ticker risk & trading rulebook: 3-class `buy`/`hold`/`sell` policy, 10-day purged time splits, exact 2D joint tuning (83,449 convex polygons), 2025 volatility regime-shift detection via `outsideScope`, and exact 1D/2D counterfactual flips | [`examples/trading-regime-5y/README.md`](examples/trading-regime-5y/README.md) |

## Quick Start

Build the [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula) CLI once, then run the single verification gate:

```sh
GRAPHULA_BIN=/path/to/graphula sh hack/ci.sh
```

If `graphula-examples` sits beside a checkout of `graphula`, `sh hack/ci.sh` resolves `../graphula/target/release/graphula` (or `debug/graphula`) automatically.

## Adding an Example Pack

Every pack under `examples/<pack-name>/` must include:
1. One or more valid `graphula/v1` JSON rule graphs (`*.json`) using **100% synthetic data** (zero real personal, customer, financial, or proprietary data).
2. A reproducible `README.md` with plain-English domain framing and runnable `graphula` CLI commands.
3. A self-contained `verify.sh` script (zero external network calls, zero external dependencies, deterministic assertions, writing any temporary files to `mktemp -d`).

See [CONTRIBUTING.md](CONTRIBUTING.md) for commit, DCO, and review rules.

## License

Apache-2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE).
