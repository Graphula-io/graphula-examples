# Graphula Examples — Repository Rules

- Identity: commit and push strictly as `veronaimars <veronaimars@users.noreply.github.com>`.
- Scope: public clean-room synthetic `graphula/v1` example packs only. Never include engine code, private R&D (`gr4ph`, `graphulai`, `graphula-voice`), real data, or `.drawio`/`.mmd` diagram files.
- Gate: run `sh hack/ci.sh` before committing or opening a PR. Every commit must follow Conventional Commits (<= 72 chars) and carry a DCO `Signed-off-by:` trailer.
