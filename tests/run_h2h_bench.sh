#!/bin/sh
set -eu

# Head-to-head DGX Spark hardware benchmark runner (strictly pinned to Cortex-X925 CPU 8!)
# Measures:
#   1. Pure-OM-2 omega-forge-ci 16-module cold / warm / incremental / 4-strand BFT (5 trials)
#   2. Standard gcc -O2 + make 16-module equivalent C11 cold / incremental (5 trials)
#   3. Algorithmic stdout parity check (all 16 Omega modules == all 16 C modules bit-for-bit!)
#   4. Unsandboxed vs execpure hostile negative-control verification
#   5. Live Diverse Double Compilation (DDC) bootstrap from 16 KB om4.bin -> omc_stage1 -> omc_stage2
#      feeding 3 independent honest strands + 1 live Trojan strand (bin/omc-trojan) into forge-ci bft!

OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
OM4="${OM4:-$HOME/canon/omega-mv/seed/rung4/om4.bin}"
OMC_SRC="${OMC_SRC:-$HOME/canon/omega-mv/seed/omc/omc.om}"
TRIALS="${TRIALS:-5}"

echo "=== [1/5] GATE SUITE (taskset -c 8) ==="
taskset -c 8 ./bin/forge-ci-gate

echo ""
echo "=== [2/5] BIT-EXACT PARITY CHECK: 16 OMEGA MODULES vs 16 C MODULES ==="
rm -rf /tmp/omfci-parity
mkdir -p /tmp/omfci-parity
taskset -c 8 make -C fixtures/c16 clean >/dev/null
taskset -c 8 make -C fixtures/c16 all >/dev/null
PARITY_OK=1
for i in 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15; do
  "$OMC" < "fixtures/om16/mod${i}.om" > "/tmp/omfci-parity/om_mod${i}"
  chmod +x "/tmp/omfci-parity/om_mod${i}"
  OM_OUT=$(taskset -c 8 "/tmp/omfci-parity/om_mod${i}")
  C_OUT=$(taskset -c 8 "fixtures/c16/out/mod${i}")
  if [ "$OM_OUT" != "$C_OUT" ]; then
    echo "PARITY FAIL mod${i}: om='$OM_OUT' c='$C_OUT'" >&2
    PARITY_OK=0
  fi
done
if [ "$PARITY_OK" != "1" ]; then
  exit 1
fi
OM_TOTAL_B=$(stat -c %s /tmp/omfci-parity/om_mod* | awk '{s+=$1} END{print s}')
C_TOTAL_B=$(stat -c %s fixtures/c16/out/mod* | awk '{s+=$1} END{print s}')
OM_MOD00_B=$(stat -c %s /tmp/omfci-parity/om_mod00)
C_MOD00_B=$(stat -c %s fixtures/c16/out/mod00)
echo "PARITY_16_OF_16=EXACT om_mod00_bytes=$OM_MOD00_B c_mod00_bytes=$C_MOD00_B om_16_total_bytes=$OM_TOTAL_B c_16_total_bytes=$C_TOTAL_B"

echo ""
echo "=== [3/5] NEGATIVE CONTROL PROOF: UNSANDBOXED vs EXECPURE KERNEL SANDBOX ==="
for h in hostile_passwd hostile_net hostile_fork; do
  "$OMC" < "tests/${h}.om" > "/tmp/omfci-parity/${h}.bin"
  chmod +x "/tmp/omfci-parity/${h}.bin"
  set +e
  RAW_OUT=$(taskset -c 8 "/tmp/omfci-parity/${h}.bin" 2>&1)
  RAW_RC=$?
  PURE_OUT=$(taskset -c 8 ./bin/forge-ci run-pure "/tmp/omfci-parity/${h}.bin" 2>&1)
  PURE_RC=$?
  set -e
  echo "HOSTILE $h: unsandboxed_rc=$RAW_RC unsandboxed_out='$RAW_OUT' | execpure_cli_rc=$PURE_RC ($PURE_OUT)"
done

echo ""
echo "=== [4/5] LIVE DIVERSE DOUBLE COMPILATION (DDC: om4.bin 16KB -> stage1 -> stage2) + BFT ==="
rm -rf /tmp/omfci-ddc
mkdir -p /tmp/omfci-ddc
T_DDC0=$(date +%s%N)
taskset -c 8 "$OM4" < "$OMC_SRC" > /tmp/omfci-ddc/omc_stage1
chmod +x /tmp/omfci-ddc/omc_stage1
taskset -c 8 /tmp/omfci-ddc/omc_stage1 < "$OMC_SRC" > /tmp/omfci-ddc/omc_stage2
chmod +x /tmp/omfci-ddc/omc_stage2
T_DDC1=$(date +%s%N)
DDC_MS=$(( (T_DDC1 - T_DDC0) / 1000000 ))
SHA_PIN=$(sha256sum "$OMC" | awk '{print $1}')
SHA_S1=$(sha256sum /tmp/omfci-ddc/omc_stage1 | awk '{print $1}')
SHA_S2=$(sha256sum /tmp/omfci-ddc/omc_stage2 | awk '{print $1}')
echo "DDC_BOOTSTRAP_MS=$DDC_MS"
echo "DDC_PINNED_SHA=$SHA_PIN"
echo "DDC_STAGE1_SHA=$SHA_S1"
echo "DDC_STAGE2_SHA=$SHA_S2"
if [ "$SHA_PIN" != "$SHA_S1" ] || [ "$SHA_S1" != "$SHA_S2" ]; then
  echo "DDC FIXPOINT MISMATCH!" >&2
  exit 1
fi
echo "DDC_FIXPOINT=EXACT_3WAY"
echo "--- Live DDC 3-of-4 BFT with Trojan Strand 3 ---"
taskset -c 8 ./bin/forge-ci bft fixtures/om16/mod00.om "$OMC" /tmp/omfci-ddc/omc_stage1 /tmp/omfci-ddc/omc_stage2 ./bin/omc-trojan /tmp/omfci-ddc/mod00_bft.bin /tmp/omfci-ddc/bft3_ddc.json
cat /tmp/omfci-ddc/bft3_ddc.json
echo "--- Live DDC 2-of-4 BFT Fail-Closed Halt ---"
set +e
taskset -c 8 ./bin/forge-ci bft fixtures/om16/mod00.om "$OMC" /tmp/omfci-ddc/omc_stage1 ./bin/omc-trojan ./bin/omc-trojan-2 /tmp/omfci-ddc/mod00_halt.bin /tmp/omfci-ddc/bft2_halt.json
HALT_RC=$?
set -e
echo "DDC_HALT_EXIT_CODE=$HALT_RC"
test "$HALT_RC" -eq 20
test ! -e /tmp/omfci-ddc/mod00_halt.bin

echo ""
echo "=== [5/5] HEAD-TO-HEAD BENCHMARK ($TRIALS TRIALS EACH, STRICTLY taskset -c 8) ==="
echo "--- Pure-OM-2 omega-forge-ci ($TRIALS trials) ---"
t=1
while [ "$t" -le "$TRIALS" ]; do
  echo "OM_TRIAL=$t"
  taskset -c 8 ./bin/forge-ci-bench
  t=$((t + 1))
done

echo "--- Standard gcc -O2 + make 16-file C11 baseline ($TRIALS trials, -j1 on CPU 8) ---"
t=1
while [ "$t" -le "$TRIALS" ]; do
  taskset -c 8 make -C fixtures/c16 clean >/dev/null
  t0=$(date +%s%N)
  taskset -c 8 make -C fixtures/c16 -j1 test >/dev/null
  t1=$(date +%s%N)
  cold_us=$(( (t1 - t0) / 1000 ))

  t2=$(date +%s%N)
  taskset -c 8 make -C fixtures/c16 -j1 all >/dev/null
  t3=$(date +%s%N)
  noop_us=$(( (t3 - t2) / 1000 ))

  # Touch mod07.c (1-file dirty incremental rebuild + test mod07 + verify)
  touch fixtures/c16/mod07.c
  t4=$(date +%s%N)
  taskset -c 8 make -C fixtures/c16 -j1 all >/dev/null
  taskset -c 8 fixtures/c16/out/mod07 >/dev/null
  t5=$(date +%s%N)
  inc1_us=$(( (t5 - t4) / 1000 ))

  # Also measure 1-file dirty rebuild + full 16-test run (apples-to-apples with make test)
  touch fixtures/c16/mod07.c
  t6=$(date +%s%N)
  taskset -c 8 make -C fixtures/c16 -j1 test >/dev/null
  t7=$(date +%s%N)
  inc_alltest_us=$(( (t7 - t6) / 1000 ))

  echo "C_TRIAL=$t GCC_COLD_16_US=$cold_us GCC_WARM_NOOP_US=$noop_us GCC_INC_1_TEST1_US=$inc1_us GCC_INC_1_TEST16_US=$inc_alltest_us"
  t=$((t + 1))
done

rm -rf /tmp/omfci-parity /tmp/omfci-ddc /tmp/omfci-bench-cache-* /tmp/omfci-gate-c*
