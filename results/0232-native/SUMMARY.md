# Strata v0.2.32 (engine 0.1.81) Native gfx803 Verification Summary

- **Date:** 2026-12-16
- **Machine:** Intel Core i5-6600 (4C/4T), 16 GB DDR4-2133 (15.06 GiB usable), Sapphire Nitro+ RX 580 8 GB (`gfx803`), Ubuntu 26.04, native zero-Docker `/mnt/fast/rocm-gfx803-sdk` + `/mnt/fast/rocm-gfx803-runtime` (ROCm 10.1).
- **Upstream tag:** `Niko1221/Strata` `v0.2.32` (`5b5df5c206da229f3b68069034b8f85d7eff482b`, engine `0.1.81`), patched with `patches/strata-v0.2.32-gfx803.patch`.
- **Model:** ISTA-DASLab `Qwen4-35B-A3B-GSQ-RCO-IQ3_S` + `Q8_0` n-gram table + built-in `blk.40` MTP + `draft_vocab_en.bin` (`64.9 MiB` draft head), `--resident-experts --kv int8 --prefill 2048 --max-context 32768 --vram-reserve-mib 576`, `STRATA_ARENA_PIN_GIB=none STRATA_ARENA_LOCK=0 STRATA_PIN_GUARD=0 STRATA_RESIDENT_HEADROOM_GIB=1.5 STRATA_WATCHDOG_S=60`.

## Patch changes in `patches/strata-v0.2.32-gfx803.patch`

1. Rebased all `gfx803` compat hunks (`hip.cmake`, `strata_geometry.cmake`, `pinned.hpp`, `strata_hip.h`, `pinned.cu`, `session.cpp`, `kernels.cu`, `generate.cpp` `3% -> 3%%`) cleanly onto `v0.2.32`.
2. Fixed `engine/src/prefill/gemm.cu` for `STRATA_HIP_GFX906`: moved `#include "gemm_r9700.inc"` after `#include <cuda_runtime.h>` so `strata_hip.h` macros are visible, and guarded `try_hipblaslt_bf16_out(...)` with `#if defined(STRATA_HIPBLASLT_AVAILABLE)`.
3. Dropped the obsolete `QsaIndexerAppendGroups` and `KvAppendQ8Groups` exclusions in `verify.cpp` (upstream `v0.2.32` now compiles both kernels on HIP).
4. **Enabled `HostGraphLaunch` (`#define STRATA_VERIFY_HGL 1`) on `STRATA_HIP_GFX906` (`engine/src/core/verify.cpp` lines 4-6),** following `@kaimrdzt`'s report on `Niko1221/Strata#8332`. When `STRATA_VERIFY_ASYNC_LAUNCH` is unset, `HostGraphLaunch` calls `hipGraphLaunch` synchronously on the calling thread (zero overhead); when `STRATA_VERIFY_ASYNC_LAUNCH=1` is set, it launches from a helper thread so the service thread immediately serves CPU doorbells.

## Verification results

### 1. Greedy 64-token determinism parity (`--spec 3 --spec-min-p 0.5`)

| Run | Binary | `STRATA_VERIFY_ASYNC_LAUNCH` | Decode tok/s | Speculation | Output tokens vs `v0.2.30` |
|---|---|---|--:|---|---|
| `det30.out` | `v0.2.30` (`0.1.79`) | n/a (compiled out) | 23.93 | 27 rounds, 37/46 (80.4%), 2.37 tok/round | baseline |
| `det32-sync.out` | `v0.2.32` (`0.1.81`) | unset (sync HGL) | 23.74 | 27 rounds, 37/46 (80.4%), 2.37 tok/round | **64/64 bit-exact identical** |
| `det32-async.out` | `v0.2.32` (`0.1.81`) | `1` (helper thread + `STRATA_LAUNCH_PROBE=1`) | 23.60 | 27 rounds, 37/46 (80.4%), 2.37 tok/round | **64/64 bit-exact identical** |

- `STRATA_LAUNCH_PROBE=1` confirmed helper-thread `HostGraphLaunch` is active on `gfx803` (`launch call handed to the helper in 0.17 to 2.24 ms`; on several windows the GPU had already rung layer 0 before the 2.2 ms handoff returned, confirming the race window reported in `#8332`).

### 2. Long thinking + structured output stress run (`#8332` pelican SVG prompt, `--spec 4 --lookup-max-t 12 --lookup-chain 2 --temperature 0.3 --max-new 4096`)

| Run | Binary | `STRATA_VERIFY_ASYNC_LAUNCH` | Generated tokens | Decode tok/s | Speculation | Status |
|---|---|---|--:|--:|---|---|
| `v0230-run1.out` | `v0.2.30` (`0.1.79`) | unset | 4,096 | 31.76 | 1,199 rounds of 12, 68.4%, 3.42 tok/round | `rc=0`, 0 hangs |
| `pelican32-async.out` | `v0.2.32` (`0.1.81`) | `1` | 4,096 | 30.68 | 1,363 rounds of 12, 65.4%, 3.01 tok/round | `rc=0`, 0 hangs |

### 3. Hermetic bundle verification (`strata-v0.2.32-gfx803-linux-x86_64.tar.gz`)

- `ld-linux-x86-64.so.2 --inhibit-cache --list` confirmed **0 host library leaks** and **0 missing `.so` dependencies** for both `bin/strata` and `bin/strata-vision`.
- `./run-strata.sh --help` exited cleanly with zero `usage()` SIGSEGV.
