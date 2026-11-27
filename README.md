# `omega-forge-ci` — Zero-Trust BFT & Hermetic `execpure` CI/CD Engine

**Pure seeded OM-2 ("Anti-SolarWinds / Anti-XZ") 4-Strand Byzantine Fault-Tolerant Build & Attestation Engine grown from 408 bytes.**

`omega-forge-ci` is a **69.3 KB** static AArch64 Linux binary (zero libc, zero Docker daemon, zero JVM/Go/Python runtime, zero external crypto libraries) compiled by Omega's seeded compiler (`seed0.bin` 408 B → `hex1` → `asm2` → `om4.bin` 16.2 KB → `omc` 962 KB). It attacks Ken Thompson's *"Reflections on Trusting Trust"* compiler-backdoor problem and CI runner supply-chain compromises at build time.

---

## Core Architecture (4 Zero-Trust Defenses)

1. **4-Strand BFT Diverse Build Consensus (`N = 3f + 1 = 4`):**
   - Compiles each target across 4 independent compiler strands, hashes every emitted static ELF with pure-OM-2 FIPS 180-4 SHA-256, and enforces strict `3-of-4` Byzantine quorum:
     - **4/4 identical ELF digests:** Executes the consensus artifact inside `execpure`, verifies test stdout, and emits a SLSA-style JSON Build Attestation Receipt (`source_sha256`, `compiler_sha256`, `artifact_sha256`, `test_stdout_sha256`, `quorum: "4/4"`, `chain_head`).
     - **3/4 (`f = 1` live Trojan compiler attack — SolarWinds/XZ simulation):** Detects the single compromised strand (even when the backdoored ELF still passes functional tests with exit `0` and identical stdout!), **auto-quarantines and unlinks** the poisoned artifact, ships the clean `3/4` consensus ELF, and writes a Forensic Quarantine Receipt naming the compromised compiler SHA-256 and poisoned ELF SHA-256.
     - **≤ 2/4 (`f ≥ 2` double-compromise, divergent OR colluding 2v2):** **Halts FAIL-CLOSED (exit `20`, `NO_QUORUM`)**, unlinks all temporary and output files, and refuses to emit or attest any binary.
   - **Live Diverse Double Compilation (DDC) verified on DGX Spark:** `om4.bin` (16.2 KB) → `omc_stage1` → `omc_stage2` reached a **3-way bit-exact SHA-256 fixpoint in 35 ms**, feeding 3 independently bootstrapped strands + 1 live Trojan compiler (`bin/omc-trojan`) into `forge-ci bft`.

2. **Hermetic Networkless `execpure` Kernel Sandbox:**
   - Executes every built test binary strictly inside Omega's built-in **`execpure`** profile:
     - **Landlock ABI-3** filesystem restriction (execute/read only beneath pinned binary inode)
     - **`PR_SET_NO_NEW_PRIVS`** + **seccomp-BPF stdio-only filter** (blocks `openat`, `socket`, `clone`/`fork`, etc.)
     - **7 `prlimit64` ceilings** (`RLIMIT_CPU=1/2s`, `FSIZE=1 MiB`, `STACK=8 MiB`, `CORE=0`, `NPROC=0`, `NOFILE=4`, `AS=128 MiB`)
   - **Zero Docker daemon, zero container image, ~330 µs per sandboxed test run.**
   - **Verified Negative Controls:** Hostile test binaries attempting `/etc/passwd` theft (`fopen`), network exfiltration (`socknew`), or `fork()` succeed unsandboxed (`rc=0`, printing `BREACH_*`) and are **100% blocked by the Linux kernel** under `execpure` (`forge-ci run-pure` exit `22`).

3. **Content-Addressed `OMEGA-MEMO` Incremental Build Cache:**
   - Keys every build unit cryptographically by `SHA-256("OMEGA-MEMO-v1|" || compiler_sha256 || source_bytes)` (never `mtime`).
   - On every cache hit, re-hashes **both** the source bytes AND the cached `.bin` ELF artifact on disk against its `.att` attestation record — defeating silent disk-cache poisoning (`CACHE_TAMPER` fail-closed exit `21`).
   - Mutating 1 module in a 16-module build graph hits **15/16** cached units and rebuilds ONLY the dirty module in **3.11 ms** (including full 16-entry ledger + disk artifact verification).

4. **Tamper-Evident FIPS 180-4 SHA-256 Attestation Chain:**
   - Every build and BFT verdict chains a canonical 216-byte binary preimage (`prev_head || seq || kind || quorum || src_sha || cmp_sha || art_sha || out_sha || memo_key`) from genesis `00..00`.
   - Mutating **1 byte** of any cached `.bin` ELF or **1 byte** of the persisted ledger file breaks `forge-ci verify` immediately (exit `21`, `TAMPER_DETECTED`).

---

## Measured DGX Spark Hardware Results (`MEASURED_DGX_SPARK_GRACE_A64`)

Strictly pinned to **Cortex-X925 CPU 8 (`taskset -c 8`, 3.9 GHz)** across **5 trials** on a realistic 16-module computational benchmark (`fixtures/om16/` vs bit-exact ISO C11 equivalent `fixtures/c16/`, **16/16 exact stdout parity**):

| Workload (16-module build + test graph, CPU 8) | `omega-forge-ci` (Pure OM-2) | `gcc -O2` + `make -j1` (ISO C11) | Speedup / Ratio | Security Guarantees |
|---|---:|---:|---:|---|
| **Cold Full Build (16 modules + tests)** | **30.56 ms** (`30,564 µs`) | 856.19 ms (`856,187 µs`) | **28.01× faster** | `execpure` sandbox + SHA-256 chain vs none |
| **Incremental 1-Module Change (15/16 hits + verify)** | **3.11 ms** (`3,114 µs`) | 28.78 ms (1 test) / 31.21 ms (16 tests) | **9.24× – 10.02× faster** | Content-addressed + disk re-hash vs `mtime` |
| **Warm 16/16 No-Op Verification** | **1.86 ms** (`1,857 µs`) | 1.86 ms (`1,859 µs`) | **1.00× (parity)** | Full SHA-256 of 16 srcs + 16 ELFs vs `stat()` |
| **Full 16-Entry Chain + 16 Artifact Verify** | **0.53 ms** (`531 µs`) | N/A | — | Fail-closed exit `21` on 1-byte tamper |
| **16-Module 4-Strand BFT Release (4/4 honest, 64 compiles)** | **99.33 ms** (`99,333 µs`) | 856.19 ms (1 unverified build) | **8.62× faster** | 4-strand BFT + `execpure` + SLSA receipt |
| **16-Module 3/4 Live Trojan Attack (16× quarantined)** | **85.93 ms** (`85,931 µs`) | Compromised silently | **9.96× faster** | Auto-quarantines live `bin/omc-trojan` |
| **1-Module BFT 2/4 Double-Compromise Halt** | **37.05 ms** (exit `20`) | Ships backdoor silently | Fail-closed | Zero artifact emitted (`shipped: false`) |
| **Compiled Module Binary Size (`mod00` / 16 total)** | **1.2 KB** (`1,244 B`) / **19.7 KB** | 68.8 KB (`70,424 B`) / 1.10 MB | **56.6× / 55.9× smaller** | Static zero-libc ELF vs dynamic glibc ELF |
| **CI Engine Binary Size (`bin/forge-ci`)** | **69.3 KB** (`70,980 B`) | — | Zero runtime deps | Pure seeded OM-2 static AArch64 ELF |

- **Security & Integrity Gate (`bin/forge-ci-gate`):** **`PASS (11 pass, 0 fail)`** — FIPS 180-4 KAT, 4/4 BFT, 3/4 live SolarWinds/XZ Trojan quarantine, 2/4 divergent & 2v2 colluding fail-closed halt (`exit 20`), 3 kernel-blocked `execpure` hostile negative controls (`/etc/passwd`, `socknew`, `fork`), 16→16→15/16 `OMEGA-MEMO` incremental cache, 1-byte `.bin` & ledger tamper detection (`exit 21`), and bit-exact 16-module independent reproducibility.

Full raw trial logs, binary hashes, forensic receipts, and honest caveats are recorded in [docs/evidence/RECEIPT.md](docs/evidence/RECEIPT.md), [docs/evidence/results.json](docs/evidence/results.json), and [docs/evidence/SHA256SUMS.txt](docs/evidence/SHA256SUMS.txt).

---

## Quick Start (Linux AArch64)

```sh
# 1. Build all pure-OM-2 binaries with pinned seeded omc
sh build.sh

# 2. Run the 11-check security, BFT, sandbox, cache, and tamper gate
taskset -c 8 ./bin/forge-ci-gate

# 3. Build a 16-module project with OMEGA-MEMO cache + execpure tests + chained ledger
./bin/forge-ci build fixtures/om16/manifest.tsv /tmp/om-cache /tmp/om-ledger.log

# 4. Independently verify the entire hash chain + every cached ELF on disk
./bin/forge-ci verify /tmp/om-ledger.log /tmp/om-cache

# 5. Run a 4-Strand BFT build (3 honest omc + 1 live Trojan compiler -> auto-quarantine!)
./bin/forge-ci bft fixtures/om16/mod00.om \
  ~/canon/omega-mv/seed/out/omc \
  ~/canon/omega-mv/seed/out/omc \
  ~/canon/omega-mv/seed/out/omc \
  ./bin/omc-trojan \
  /tmp/mod00.bin /tmp/mod00-attest.json

# 6. Run the full head-to-head benchmark vs gcc -O2 + make
sh tests/run_h2h_bench.sh
```

---

## Honest Caveats & Boundaries

1. **Compile speed vs runtime optimization:** `omc` is a single-pass non-optimizing AArch64 compiler. It compiles 16 modules ~28× faster than `gcc -O2 + GNU ld`, while `gcc -O2` produces faster tight inner loops for long-running compute workloads.
2. **Single-core CPU pinning:** Benchmarks ran strictly pinned to Cortex-X925 CPU 8 (`taskset -c 8`, `make -j1`) for fair apples-to-apples isolation on shared hardware. Parallel `make -j16` would speed up `gcc` wall time on an idle 20-core machine, and parallelizing the 4 BFT strands across 4 cores would likewise accelerate `forge-ci bft` ~3–4×.
3. **True compiler-implementation diversity:** Our live DDC proof verified a 3-way bit-exact bootstrap from 16 KB `om4.bin → omc_stage1 → omc_stage2` and defeated live binary-level Trojan strand replacement (`bin/omc-trojan`). Eliminating a hypothetical backdoor concealed inside `om4.bin` or `omc.om` source itself requires including an independently implemented compiler (such as Omega NG or a clean-room compiler) as one of the 4 BFT strands.
4. **Software SHA-256 overhead on 962 KB `omc`:** Pure scalar OM-2 SHA-256 hashes the 962 KB `omc` binary in ~17.5 ms per strand (hence ~71.8 ms for a single-module cold 4-strand CLI run, amortized to 6.2 ms/module across a 16-module release). Hardware ARMv8 SHA-256 instructions (`SHA256H`/`SHA256SU0`) would cut strand hashing >10×.
5. **Linux AArch64 `execpure` scope:** `execpure` is Linux AArch64 only and enforces a strict stdio-only profile (test suites that legitimately require temporary files, local sockets, or subprocesses cannot run under `execpure` without an explicitly relaxed sandbox policy). Attestations provide FIPS 180-4 SHA-256 tamper-evident hash chaining without external asymmetric KMS/Ed25519 signing keys.

---

## Repository Layout

- `src/fc_state.om` — Constants, globals, and text tables
- `src/fc_io.om` — Buffered formatting, integer/hex output, file & CLI argument I/O
- `src/fc_crypto.om` — Pure-OM-2 FIPS 180-4 SHA-256 file/buffer hashing, `OMEGA-MEMO` key derivation, tamper-evident hash-chain ledger + disk verifier
- `src/fc_exec.om` — Packed argv builder, `execprog` compiler runner, hermetic `execpure` kernel sandbox runner
- `src/fc_memo.om` — Content-addressed `OMEGA-MEMO` cache & manifest build runner
- `src/fc_bft.om` — 4-Strand BFT consensus engine (`4/4`, `3/4` auto-quarantine, `2/4` fail-closed exit `20`, SLSA JSON receipts)
- `src/fc_main.om` — `bin/forge-ci` CLI (`build`, `bft`, `verify`, `run-pure`, `sha256`)
- `src/omc_trojan.om`, `src/omc_trojan2.om` — Real compiled Trojan compiler binaries for live SolarWinds/XZ attack verification
- `tests/forge_ci_gate.om`, `tests/forge_ci_bench.om`, `tests/run_h2h_bench.sh` — Pure-OM-2 gate suite, benchmark runner, and H2H harness
- `tests/hostile_{passwd,net,fork}.om` — Hostile sandbox negative controls
- `fixtures/om16/`, `fixtures/c16/` — Bit-exact 16-module Omega and ISO C11 benchmark projects
- `docs/evidence/` — `RECEIPT.md`, `results.json`, `SHA256SUMS.txt`
