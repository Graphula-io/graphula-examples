# Contributing to Graphula Examples

## Scope

This repository hosts clean-room synthetic `graphula/v1` domain packs, reproducible CLI walkthroughs, and deterministic verification scripts. Core engine changes belong in [`Graphula-io/graphula`](https://github.com/Graphula-io/graphula).

## Rules

1. **Synthetic data only:** Never include real taxpayer, customer, market, account, or proprietary data. Clearly state synthetic framing in every example `README.md`.
2. **Zero external dependencies & offline verification:** Example generators and `verify.sh` scripts must use only standard POSIX shell, stdlib Python (`python3 -I -B`), or `graphula` CLI binaries.
3. **Diagram hygiene:** Standardize on static SVGs for visuals; do not commit `.drawio` XML or `.mmd` Mermaid source files.
4. **One gate of record:** Run `sh hack/ci.sh` locally and verify it exits `0` before opening a PR.
5. **Commits & DCO:**
   - Use Conventional Commits (`feat`, `fix`, `docs`, `test`, `refactor`, `ci`, `chore`), imperative lowercase subject <= 72 characters, one logical change per commit.
   - Sign off every commit under [DCO](DCO) (`git commit -s`). Never add co-author or attribution trailers.
   - Stage files by explicit path only.
