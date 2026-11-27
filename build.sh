#!/bin/sh
set -eu

OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
SHA256_OM="${SHA256_OM:-$HOME/canon/omega-mv/seed/ng/sha256.om}"
PINNED_OMC_SHA="28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072"

if [ ! -x "$OMC" ]; then
  echo "ERROR: omc not found or not executable at $OMC" >&2
  exit 1
fi
if [ ! -r "$SHA256_OM" ]; then
  echo "ERROR: sha256.om not found at $SHA256_OM" >&2
  exit 1
fi

ACTUAL_SHA=$(sha256sum "$OMC" | awk '{print $1}')
if [ "${ALLOW_UNPINNED_OMC:-0}" != "1" ] && [ "$ACTUAL_SHA" != "$PINNED_OMC_SHA" ]; then
  echo "ERROR: omc sha256 mismatch: got $ACTUAL_SHA, pinned $PINNED_OMC_SHA" >&2
  exit 2
fi

mkdir -p bin

compile_om() {
  target="$1"
  shift
  echo "[omega-forge-ci] compiling $target with omc ($ACTUAL_SHA)"
  {
    printf 'om2\n'
    cat "$@"
  } | "$OMC" > "${target}.tmp"
  chmod +x "${target}.tmp"
  mv -f "${target}.tmp" "$target"
}

CORE="src/fc_state.om src/fc_io.om src/fc_crypto.om src/fc_exec.om src/fc_memo.om src/fc_bft.om"

compile_om bin/forge-ci "$SHA256_OM" $CORE src/fc_main.om
compile_om bin/forge-ci-gate "$SHA256_OM" $CORE tests/forge_ci_gate.om
compile_om bin/forge-ci-bench "$SHA256_OM" $CORE tests/forge_ci_bench.om
compile_om bin/omc-trojan src/omc_trojan.om
compile_om bin/omc-trojan-2 src/omc_trojan2.om

ls -lh bin/forge-ci bin/forge-ci-gate bin/forge-ci-bench bin/omc-trojan bin/omc-trojan-2
sha256sum bin/forge-ci bin/forge-ci-gate bin/forge-ci-bench bin/omc-trojan bin/omc-trojan-2
