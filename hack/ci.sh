#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

echo "==> [ci] 1. workflow hygiene (hosted CI must delegate to local hack/ci.sh)"
if [ -d ".github/workflows" ]; then
  if [ ! -f ".github/workflows/ci.yml" ] || ! grep -q "sh hack/ci.sh" ".github/workflows/ci.yml"; then
    echo "FAIL: .github/workflows/ci.yml must delegate to sh hack/ci.sh" >&2
    exit 1
  fi
fi

echo "==> [ci] 2. diagram format hygiene (no .drawio or .mmd files)"
BAD_DIAGRAMS="$(find "$ROOT" -path "$ROOT/.git" -prune -o -path "$ROOT/_graphula" -prune -o \( -name '*.drawio' -o -name '*.mmd' \) -print)"
if [ -n "$BAD_DIAGRAMS" ]; then
  echo "FAIL: .drawio and .mmd diagram sources are not accepted; use static SVGs:" >&2
  echo "$BAD_DIAGRAMS" >&2
  exit 1
fi

echo "==> [ci] 3. resolve graphula CLI binary"
GRAPHULA_BIN="${GRAPHULA_BIN:-}"
if [ -z "$GRAPHULA_BIN" ]; then
  for cand in \
    "$ROOT/_graphula/target/release/graphula" \
    "$ROOT/../graphula/target/release/graphula" \
    "$ROOT/../graphula/target/debug/graphula"; do
    if [ -x "$cand" ]; then
      GRAPHULA_BIN="$cand"
      break
    fi
  done
fi
if [ -z "$GRAPHULA_BIN" ] && command -v graphula >/dev/null 2>&1; then
  GRAPHULA_BIN="$(command -v graphula)"
fi
if [ -z "$GRAPHULA_BIN" ] || [ ! -x "$GRAPHULA_BIN" ]; then
  echo "FAIL: graphula binary not found; build Graphula-io/graphula or set GRAPHULA_BIN" >&2
  exit 1
fi
export GRAPHULA_BIN
echo "  using GRAPHULA_BIN=$GRAPHULA_BIN"

echo "==> [ci] 4. validate every example graphula/v1 JSON schema"
GRAPH_COUNT=0
for gf in "$ROOT"/examples/*/*.json; do
  [ -f "$gf" ] || continue
  "$GRAPHULA_BIN" validate "$gf"
  GRAPH_COUNT=$((GRAPH_COUNT + 1))
done
if [ "$GRAPH_COUNT" -eq 0 ]; then
  echo "FAIL: no example JSON graphs found under examples/*/*.json" >&2
  exit 1
fi
echo "  validated $GRAPH_COUNT example graph(s)"

echo "==> [ci] 5. run every example verification suite"
SUITE_COUNT=0
for vs in "$ROOT"/examples/*/verify.sh; do
  [ -f "$vs" ] || continue
  echo "  running $(basename -- "$(dirname -- "$vs")")/verify.sh..."
  sh "$vs"
  SUITE_COUNT=$((SUITE_COUNT + 1))
done
if [ "$SUITE_COUNT" -eq 0 ]; then
  echo "FAIL: no verify.sh suites found under examples/*/verify.sh" >&2
  exit 1
fi
echo "  passed $SUITE_COUNT verification suite(s)"

echo "==> [ci] 6. DCO sign-off check"
if GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git rev-parse --verify HEAD >/dev/null 2>&1; then
  BAD_COMMITS=""
  for sha in $(GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git rev-list --no-merges HEAD); do
    if ! GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null git show -s --format=%B "$sha" | grep -q '^Signed-off-by: '; then
      BAD_COMMITS="$BAD_COMMITS $sha"
    fi
  done
  if [ -n "$BAD_COMMITS" ]; then
    echo "FAIL: commits missing DCO Signed-off-by trailer:$BAD_COMMITS" >&2
    exit 1
  fi
  echo "  all commits carry Signed-off-by trailer"
else
  echo "  no commits yet; skipping commit-history DCO check"
fi

echo "==> [ci] GREEN"
