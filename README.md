<!-- markframe:start -->
<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/hero.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/hero-light.svg"/><img src="./assets/hero.svg" width="100%" alt="Graphula Examples -- Clean-room domain packs for exact rule geometry."/></picture>
</p>

<p align="center">
  <a href="#showcase-packs"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/nav-showcase-packs.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/nav-showcase-packs-light.svg"/><img src="./assets/nav-showcase-packs.svg" alt="Showcase Packs"/></picture></a>&nbsp;
  <a href="#verification-matrix"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/nav-verification-matrix.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/nav-verification-matrix-light.svg"/><img src="./assets/nav-verification-matrix.svg" alt="Verification Matrix"/></picture></a>&nbsp;
  <a href="#quick-start"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/nav-quick-start.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/nav-quick-start-light.svg"/><img src="./assets/nav-quick-start.svg" alt="Quick Start"/></picture></a>&nbsp;
  <a href="https://github.com/Graphula-io/graphula"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/nav-core-engine.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/nav-core-engine-light.svg"/><img src="./assets/nav-core-engine.svg" alt="Core Engine"/></picture></a>&nbsp;
  <a href="https://graphula-io.github.io/graphula/"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/nav-live-demos.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/nav-live-demos-light.svg"/><img src="./assets/nav-live-demos.svg" alt="Live Demos"/></picture></a>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/stats.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/stats-light.svg"/><img src="./assets/stats.svg" width="100%" alt="VERIFIED ON UBUNTU + MACOS · sh hack/ci.sh -- DOMAIN PACKS: 5, 2D TUNING: 83,449, PARETO BREAK: F1 = 1, REGIME SHIFT: 264 / 595"/></picture>
</p>

---
<!-- markframe:end -->

**Graphula Examples** hosts clean-room synthetic domain packs, runnable CLI walkthroughs, and deterministic verification suites built on [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula).

This repository keeps `Graphula-io/graphula` core focused on the exact rational geometry engine while giving users and contributors a dedicated home for domain packs, calibration demos, and counterfactual walkthroughs.

<!-- markframe:block:synthetic-notice:start -->
<p align="center">
  <a href="CONTRIBUTING.md">
    <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/callout-synthetic-notice.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/callout-synthetic-notice-light.svg"/><img src="./assets/callout-synthetic-notice.svg" width="100%" alt="NOTE: 100% clean-room synthetic data and zero external runtime dependencies"/></picture>
  </a>
</p>
<!-- markframe:block:synthetic-notice:end -->

## Showcase Packs

<!-- markframe:block:flagship-trading:start -->
<p align="center">
  <a href="examples/trading-regime-5y/README.md">
    <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/feature-flagship-trading.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/feature-flagship-trading-light.svg"/><img src="./assets/feature-flagship-trading.svg" width="100%" alt="5-year synthetic trading policy: 83,449 exact 2D polygons &amp; honest refusal"/></picture>
  </a>
</p>
<!-- markframe:block:flagship-trading:end -->

<!-- markframe:block:core-pack-cards:start -->
<p align="center">
  <a href="examples/us-tax-cliffs/README.md"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/card-core-pack-cards-us-tax-cliffs.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/card-core-pack-cards-us-tax-cliffs-light.svg"/><img src="./assets/card-core-pack-cards-us-tax-cliffs.svg" width="48.8%" alt="us-tax-cliffs"/></picture></a>&nbsp;
  <a href="examples/brand-impersonation/README.md"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/card-core-pack-cards-brand-impersonation.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/card-core-pack-cards-brand-impersonation-light.svg"/><img src="./assets/card-core-pack-cards-brand-impersonation.svg" width="48.8%" alt="brand-impersonation"/></picture></a>
  <br/>
  <a href="examples/web-categorization/README.md"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/card-core-pack-cards-web-categorization.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/card-core-pack-cards-web-categorization-light.svg"/><img src="./assets/card-core-pack-cards-web-categorization.svg" width="48.8%" alt="web-categorization"/></picture></a>&nbsp;
  <a href="examples/derived-categorization/README.md"><picture><source media="(prefers-color-scheme: dark)" srcset="./assets/card-core-pack-cards-derived-categorization.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/card-core-pack-cards-derived-categorization-light.svg"/><img src="./assets/card-core-pack-cards-derived-categorization.svg" width="48.8%" alt="derived-categorization"/></picture></a>
</p>
<!-- markframe:block:core-pack-cards:end -->

## Verification Matrix

<!-- markframe:block:catalog-table:start -->
<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/table-catalog-table.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/table-catalog-table-light.svg"/><img src="./assets/table-catalog-table.svg" width="100%" alt="TABLE 1: VERIFIED PACK MATRIX EXECUTED BY SH HACK/CI.SH ON UBUNTU + MACOS"/></picture>
</p>
<!-- markframe:block:catalog-table:end -->

Direct links to every pack directory and verification suite:

- [`examples/trading-regime-5y/`](examples/trading-regime-5y/) ([README](examples/trading-regime-5y/README.md) · [`verify.sh`](examples/trading-regime-5y/verify.sh))
- [`examples/us-tax-cliffs/`](examples/us-tax-cliffs/) ([README](examples/us-tax-cliffs/README.md) · [`verify.sh`](examples/us-tax-cliffs/verify.sh))
- [`examples/brand-impersonation/`](examples/brand-impersonation/) ([README](examples/brand-impersonation/README.md) · [`verify.sh`](examples/brand-impersonation/verify.sh))
- [`examples/web-categorization/`](examples/web-categorization/) ([README](examples/web-categorization/README.md) · [`verify.sh`](examples/web-categorization/verify.sh))
- [`examples/derived-categorization/`](examples/derived-categorization/) ([README](examples/derived-categorization/README.md) · [`verify.sh`](examples/derived-categorization/verify.sh))

## Quick Start

Build the [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula) CLI once, then run the single verification gate:

<!-- markframe:block:verify-terminal:start -->
<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="./assets/code-verify-terminal.svg"/><source media="(prefers-color-scheme: light)" srcset="./assets/code-verify-terminal-light.svg"/><img src="./assets/code-verify-terminal.svg" width="100%" alt="SESSION 1: VALIDATE ALL 9 GRAPHS AND RUN ALL 5 OFFLINE VERIFICATION SUITES"/></picture>
</p>

<details>
<summary>Copy runnable commands</summary>

```bash
GRAPHULA_BIN=../graphula/target/release/graphula sh hack/ci.sh
```

</details>
<!-- markframe:block:verify-terminal:end -->

If `graphula-examples` sits beside a checkout of `graphula`, `sh hack/ci.sh` resolves `../graphula/target/release/graphula` (or `debug/graphula`) automatically.

## Adding an Example Pack

Every pack under `examples/<pack-name>/` must include:
1. One or more valid `graphula/v1` JSON rule graphs (`*.json`) using **100% synthetic data** (zero real personal, customer, financial, or proprietary data).
2. A reproducible `README.md` with plain-English domain framing and runnable `graphula` CLI commands.
3. A self-contained `verify.sh` script (zero external network calls, zero external dependencies, deterministic assertions, writing any temporary files to `mktemp -d`).

See [CONTRIBUTING.md](CONTRIBUTING.md) for commit, DCO, and review rules.

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
