# `omega-forge-ci` Hardware Evidence Receipt

- **Evidence Class:** `MEASURED_DGX_SPARK_GRACE_A64`
- **Date (UTC):** `2026-11-27T00:34:00Z`
- **Host:** NVIDIA DGX Spark (`spark-b87b`), `Linux 7.0.0-1019-nvidia #19~24.04.2-Ubuntu SMP PREEMPT_DYNAMIC aarch64`
- **Dedicated CPU Pin:** **Cortex-X925 CPU 8** (`taskset -c 8`, max 3,900 MHz; zero GPU access)
- **Baseline Toolchain:** `gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0`, `GNU Make 4.3`
- **Pinned Omega Compiler:** `~/canon/omega-mv/seed/out/omc` (`962,240 B`, SHA-256 `28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`)
- **Seed Lineage:** `seed0.bin` (`408 B`, `seed0.hex` SHA-256 `baaf081fe6055a768485c5d25d7435681ce00b04cfa80b26c48169f78944e14d`) → `om4.bin` (`16,200 B`) → `omc` (`962,240 B`)

---

## 1. Built Pure-OM-2 Artifacts (Static AArch64 ELFs, Zero Libc)

Built via `sh build.sh` with pinned `omc`:

| Binary | Size (Bytes) | Size (KB) | SHA-256 |
|---|---:|---:|---|
| `bin/forge-ci` | 70,980 | 69.32 | `984a8baf4ee39ed80cb3d11ca60f4012ff6668b7a55aff0838354cc077f391b2` |
| `bin/forge-ci-gate` | 78,708 | 76.86 | `f1ed82466bbfbb14aa5ce5e8f22225dc1e168423739a7c193143862d8b98f62e` |
| `bin/forge-ci-bench` | 71,924 | 70.24 | `b3f144d35c54146071f515fa922f953c46083964af579f8e63df42ed64ff59da` |
| `bin/omc-trojan` | 3,496 | 3.41 | `9f91f086adc23a568a58e19020d8ccd4554b9989105afaa756bdfd80a6bf3bf6` |
| `bin/omc-trojan-2` | 3,492 | 3.41 | `5fb3b9cc4dd3947dd8c801fab491bfca705c18a68901ba055e5a9085d1067989` |

---

## 2. Security, BFT, Sandbox, Cache & Tamper Gate (`taskset -c 8 ./bin/forge-ci-gate`)

**Verdict:** `PASS (11 pass, 0 fail)`

```text
=== OMEGA-FORGE-CI SECURITY & INTEGRITY GATE SUITE (PURE OM-2) ===
[PASS] G1  FIPS 180-4 SHA-256 KAT parity (empty + abc)
[PASS] G2  4-Strand BFT Honest Quorum (4/4 identical ELFs + execpure + SLSA receipt)
[PASS] G3  Live SolarWinds/XZ Trojan Attack (3/4 f=1 caught & auto-quarantined)
[PASS] G4a Double-Compromise Divergent Halt (2/4 f=2 fail-closed exit 20, zero artifact)
[PASS] G4b Double-Compromise Colluding Halt (2v2 f=2 fail-closed exit 20, zero artifact)
[PASS] G5  Hermetic execpure Negative Control: /etc/passwd theft blocked by kernel [rc=77 sig=0]
[PASS] G6  Hermetic execpure Negative Control: socknew network exfil blocked by kernel [rc=78 sig=0]
[PASS] G7  Hermetic execpure Negative Control: fork bomb blocked by kernel [rc=79 sig=0]
[PASS] G8  OMEGA-MEMO 16-module cache (16 cold -> 16/16 warm -> 15/16 dirty-1 hit)
[PASS] G9  Tamper-Evident Chain & Artifact Tamper Detection (1-byte flip -> exit 21)
[PASS] G10 Bit-Exact 16-Module Reproducibility across independent cold caches
GATE VERDICT: PASS (11 pass, 0 fail)
```

### Negative Control Proof: Unsandboxed Execution vs `execpure` Kernel Sandbox

| Hostile Fixture | Attack Syscall | Unsandboxed (Standard CI) | Inside `forge-ci run-pure` (`execpure`) |
|---|---|---|---|
| `tests/hostile_passwd.om` | `fopen("/etc/passwd", O_RDONLY)` | `rc=0`, stdout: `BREACH_READ_PASSWD` | **BLOCKED** (`child_rc=77`, `cli_rc=22`, `237 µs`) |
| `tests/hostile_net.om` | `socknew(AF_INET, SOCK_STREAM, 0)` | `rc=0`, stdout: `BREACH_SOCKET_OPEN` | **BLOCKED** (`child_rc=78`, `cli_rc=22`, `196 µs`) |
| `tests/hostile_fork.om` | `fork()` | `rc=0`, stdout: `BREACH_FORK_OK` (×2) | **BLOCKED** (`child_rc=79`, `cli_rc=22`, `357 µs`) |

---

## 3. Live Diverse Double Compilation (DDC) + SolarWinds/XZ Attack Receipts

Bootstrapped cleanly from `om4.bin` (`16,200 B`) on CPU 8:
- `om4.bin < omc.om > omc_stage1` → `omc_stage1 < omc.om > omc_stage2` completed in **`35 ms`** (`DDC_BOOTSTRAP_MS=35`).
- **3-Way Exact Fixpoint:**
  - `pinned omc`: `28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`
  - `omc_stage1`: `28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`
  - `omc_stage2`: `28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`

### Live `3/4` Trojan Quarantine Receipt (`pinned omc`, `omc_stage1`, `omc_stage2`, `bin/omc-trojan`)

```json
{
  "schema": "omega-forge-ci/slsa-bft-v1",
  "verdict": "HEALED_3_OF_4_QUARANTINED",
  "quorum": "3/4",
  "shipped": true,
  "source_sha256": "cee39109453328956aecfde8431ba602e68c4695fb32ef796f55e88a61a75777",
  "compiler_sha256": "28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072",
  "artifact_sha256": "5a04d552083020b7f84d7e15b931dd82a78d28053ffc5d392399f25dc82f247b",
  "test_stdout_sha256": "81f972527b47f65293f1d9f0be7550dc93be877bb4cd12fb3a151da0f3a974e1",
  "quarantined_strand": 3,
  "quarantined_compiler_sha256": "9f91f086adc23a568a58e19020d8ccd4554b9989105afaa756bdfd80a6bf3bf6",
  "poisoned_artifact_sha256": "52bd973318057406e0cb983478a444b19cc249d778550b76e3c81abb6473a57e",
  "elapsed_us": 55539,
  "chain_head": "e38f46882b32f8822e18ce5c9f681e6d1643687c1e61e3a42c3d19b0f313836b"
}
```

### Live `2/4` Double-Compromise Fail-Closed Halt (`pinned omc`, `omc_stage1`, `bin/omc-trojan`, `bin/omc-trojan-2`)
- **CLI Output:** `FORGE-CI BFT verdict=NO_QUORUM_FAIL_CLOSED quorum=2/4 quarantined=none elapsed_us=37166 artifact_sha256=0000...0000 chain_head=8fe770523186fdf260f096570b32827b925a131848dfb5a5b439b6011ef63fd9`
- **Exit code:** **`20`** (`NO_QUORUM`), output binary file verified absent (`test ! -e`).

---

## 4. Head-to-Head Hardware Benchmark (5 Trials Each, Strictly `taskset -c 8`)

Command: `sh tests/run_h2h_bench.sh`

### Algorithmic Parity & Output Binary Footprint
- **16-module stdout parity (`fixtures/om16` vs `fixtures/c16`):** **`EXACT_16_OF_16`**
- `mod00` binary size: Omega **`1,244 B`** vs C `gcc -O2` **`70,424 B`** (**`56.61× smaller`**)
- All 16 binaries combined: Omega **`20,144 B`** vs C `gcc -O2` **`1,126,784 B`** (**`55.94× smaller`**)
- Single binary execution time (50 runs, CPU 8): `om_mod00` median **`519.2 µs`** (min `317.3 µs`) vs `c_mod00` median **`483.3 µs`** (min `439.4 µs`)

### Measured Wall-Clock Latency (5 Trials, Median / Min / Max)

| Benchmark Scenario | Median (µs) | Median (ms) | Min (µs) | Max (µs) | All 5 Raw Trials (µs) |
|---|---:|---:|---:|---:|---|
| **Omega Cold Full Build (16 mods + `execpure` + SHA-256 + ledger)** | **30,564** | **30.564** | 29,438 | 31,513 | `29438, 30200, 31513, 30564, 31364` |
| ↳ *Cold 16-mod compile subtotal (`omc`)* | *4,697* | *4.697* | *4,606* | *4,711* | `4711, 4606, 4697, 4639, 4701` |
| ↳ *Cold 16-mod `execpure` sandbox subtotal* | *5,273* | *5.273* | *4,774* | *6,185* | `4886, 4774, 6156, 5273, 6185` |
| **Omega Warm 16/16 `OMEGA-MEMO` Cryptographic Hit** | **1,857** | **1.857** | 1,775 | 1,948 | `1830, 1775, 1857, 1948, 1948` |
| **Omega Incremental 1-Module Change (15/16 hits + 1 dirty + full verify)** | **3,114** | **3.114** | 2,976 | 3,217 | `3087, 2976, 3159, 3217, 3114` |
| ↳ *Full 16-entry ledger + 16 `.bin` disk SHA-256 verify* | *531* | *0.531* | *529* | *532* | `532, 531, 529, 529, 532` |
| **Omega 4-Strand BFT 16-Module Release (4/4 honest, 64 compiles)** | **99,333** | **99.333** | 98,513 | 102,226 | `98513, 99333, 99273, 102226, 99904` |
| **Omega 4-Strand BFT 16-Module Live Trojan Attack (3/4, 16× quar)** | **85,931** | **85.931** | 81,828 | 86,849 | `81828, 85931, 83584, 86849, 86359` |
| **Omega 4-Strand BFT 1-Module Cold CLI (4/4 honest)** | **71,825** | **71.825** | 71,764 | 72,052 | `71825, 71798, 71764, 72052, 71923` |
| **Omega 4-Strand BFT 1-Module Cold CLI (3/4 Trojan, strand 3 quar)** | **54,459** | **54.459** | 54,390 | 54,783 | `54390, 54459, 54404, 54739, 54783` |
| **Omega 4-Strand BFT 1-Module Cold CLI (2/4 fail-closed halt, rc=20)** | **37,052** | **37.052** | 37,003 | 37,118 | `37003, 37018, 37052, 37118, 37053` |
| **`gcc -O2` + `make -j1` Cold Full Build (16 files + tests)** | **856,187** | **856.187** | 852,429 | 867,230 | `867230, 856187, 860897, 852429, 853540` |
| **`gcc -O2` + `make -j1` Warm No-Op (`mtime`-only `make all`)** | **1,859** | **1.859** | 1,655 | 2,530 | `1761, 1859, 2530, 2235, 1655` |
| **`gcc -O2` + `make -j1` Incremental 1-File Rebuild + 1 Test** | **28,782** | **28.782** | 27,593 | 29,185 | `27593, 29185, 28873, 28782, 28390` |
| **`gcc -O2` + `make -j1` Incremental 1-File Rebuild + 16 Tests** | **31,205** | **31.205** | 30,431 | 31,521 | `30431, 31521, 31074, 31404, 31205` |

### Summary Speedup Ratios (Derived from Exact Medians)
- **Cold 16-Module Build (`omega-forge-ci` vs `gcc -O2 + make`):** **`28.01×`** faster (`30.56 ms` vs `856.19 ms`)
- **Incremental 1-Module Change (`omega-forge-ci` vs `gcc -O2 + make`):** **`9.24×`** faster vs 1-test (`3.11 ms` vs `28.78 ms`) and **`10.02×`** faster vs 16-test (`3.11 ms` vs `31.21 ms`)
- **`OMEGA-MEMO` Incremental vs Omega Cold:** **`9.82×`** faster (`3.11 ms` vs `30.56 ms`); Warm 16/16 Hit vs Omega Cold: **`16.46×`** faster (`1.86 ms` vs `30.56 ms`)
- **Full 16-Module 4-Strand BFT Release vs Single Unverified `gcc -O2` Build:** **`8.62×`** faster (`99.33 ms` vs `856.19 ms`)
- **Full 16-Module 3/4 Live Trojan Attack Quarantine vs Single Unverified `gcc -O2` Build:** **`9.96×`** faster (`85.93 ms` vs `856.19 ms`)
- **Deterministic 16-Module Cold Chain Head (identical across all 5 trials):** `f03c7784bd0ab3611668c6a717ad9eaf57e5a9445829dd47346317eb4a73b35c`

---

## 5. Honest Caveats

1. **Compile speed vs codegen optimization:** `omc` is a single-pass non-optimizing AArch64 static ELF compiler, while `gcc -O2` runs multi-pass optimization and dynamic linking (`ld`). For long-running compute-bound binaries, `gcc -O2` emits faster loop code than single-pass `omc` (for our 1,024-round modules, zero dynamic-loader overhead keeps `om_mod00` median `519 µs` close to `c_mod00` median `483 µs`).
2. **Single-core CPU pinning (`taskset -c 8`, `make -j1`):** All measurements ran on one dedicated Cortex-X925 core for isolation on shared DGX Spark hardware. Multi-core `make -j16` would reduce `gcc` wall time on an idle 20-core machine; parallelizing `omega-forge-ci`'s 4 BFT strands across 4 cores would similarly cut BFT latency ~3–4×.
3. **Compiler diversity boundary:** Our live DDC verification proves bit-exact bootstrap consistency from 16 KB `om4.bin → omc_stage1 → omc_stage2` and defeats live compiler-binary substitution (`bin/omc-trojan`). Detecting a latent backdoor authored inside `om4.bin` or `omc.om` source itself requires adding an independently implemented compiler (e.g., Omega NG or a clean-room compiler) as one of the BFT strands.
4. **Pure-OM-2 scalar SHA-256 on 962 KB `omc`:** Hashing the 962,240-byte `omc` binary in software scalar OM-2 SHA-256 takes ~17.5 ms per strand. That accounts for ~70 ms of the 71.8 ms single-module cold 4/4 BFT time and explains why 3/4 with the 3.5 KB `omc-trojan` binary is ~54.5 ms (~17.3 ms less hashing) and 2/4 with two 3.5 KB Trojans is ~37.1 ms (~34.7 ms less hashing). Across a 16-module release build, strand compiler hashes amortize to `6.21 ms/module` (`99.33 ms / 16`).
5. **`execpure` and attestation scope:** `execpure` is Linux AArch64 only and enforces strict stdio-only execution (test suites requiring temp files, sockets, or subprocesses cannot run unmodified under `execpure`). The tamper-evident ledger uses FIPS 180-4 SHA-256 hash chaining without external asymmetric KMS/Ed25519 signing keys.
