# Graphula Examples

Clean-room synthetic domain packs, CLI walkthroughs, and reproducible showcases built on [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula).

This repository keeps `Graphula-io/graphula` core focused on the exact rational geometry engine while giving community contributors and users a dedicated home for domain packs, calibration demos, and counterfactual walkthroughs.

## Examples

| Pack | Domain & Concepts Demonstrated | Entrypoint |
|---|---|---|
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
