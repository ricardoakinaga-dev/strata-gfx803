# Strata v0.2.35 Multi-Model Native gfx803 Verification Summary

- **Date:** 2026-12-19
- **Machine:** Intel Core i5-6600 (4C/4T), 16 GB DDR4-2133 (15.06 GiB usable), Sapphire Nitro+ RX 580 8 GB (`gfx803`), Ubuntu 26.04, native zero-Docker ROCm 10.1 SDK + universal runtime (`strata-v0.2.35-gfx803-linux-x86_64.tar.gz`, 150 MB).
- **Upstream tag:** `Niko1221/Strata` `v0.2.35` (`da3175252c22`, engine `0.1.85` / `strata-inkling 0.1.83`), patched with `patches/strata-v0.2.35-gfx803.patch` (13 files, +67 / -12 lines).
- **Bundle SHA-256:** `0abe2ddc972d3e830d67f5aa38bf9084dfba340e9143b7ac123554688dfdf243` (`strata-v0.2.35-gfx803-linux-x86_64.tar.gz`)

## Patch changes in `patches/strata-v0.2.35-gfx803.patch`

1. Rebased all `gfx803` compat hunks (`hip.cmake`, `strata_geometry.cmake`, `pinned.hpp`, `strata_hip.h`, `pinned.cu`, `session.cpp`, `verify.cpp` `#8332` `STRATA_VERIFY_HGL=1`, `gemm.cu`, `kernels.cu`, `generate.cpp`) cleanly onto `v0.2.35`.
2. **Enabled Inkling 2 Mini (`strata-inkling`) on `gfx803`:** added a 4-line `#if defined(__gfx803__)` scalar FP16 fallback in `engine/src/inkling2/hip/ink_hip_common.hip.h` for `fdot2_f32` (Polaris lacks `v_dot2_f32_f16`; WMMA and SDOT4 were already guarded off and reductions already pass explicit width 32 to `__shfl_xor`).
3. **Enabled Qwen 3.6 35B-A3B (`strata-q36` and `STRATA_HAVE_QWEN35=1` inside `strata`):** mapped `cublasGemmStridedBatchedEx` to `hipblasGemmStridedBatchedEx` in `engine/include/strata/platform/hip_compat/cublas_v2.h` and lifted the `NOT STRATA_HIP_GFX906` gate in `engine/cmake/strata_gpu_engine.cmake`.
4. **Built Qwen 3.8 Flash-Next 80B-A3B (`strata-flash-next`):** compiled the same wave64 `v0.2.35` engine with `-DSTRATA_GEOMETRY=flash_next` for Polaris hosts with 48-64 GB RAM.

## Verification results

### 1. Qwen 4 35B-A3B (`strata 0.1.85`, `GSQ-RCO-IQ3_S` + `blk.40` MTP, `--resident-experts`, `0` disk reads)

| Test | Context | VRAM slots | Decode tok/s | Prefill tok/s | Parity vs `v0.2.32` |
|---|---:|---:|---:|---:|---|
| `det64_32k` (temp 0, 64 tok) | 32K | 2,798 | `23.84` | `7.92` | **64/64 exact** |
| `pel32k_def` (temp 0.3, 4,096 tok) | 32K | 2,798 | **`31.53`** | `25.89` | `rc=0`, 0 hangs |
| `prose1k_98k` (temp 0, 256 tok) | 98K | 2,119 | **`20.78`** | `56.90` | clean |
| `code1k_98k` (temp 0, 256 tok) | 98K | 2,119 | `16.87` | `113.95` | clean |
| `code8k_98k` (temp 0, 256 tok) | 98K | 2,119 | `20.15` | `173.24` | clean |
| `det64_256k_kv` (`--kv-resident 20480`) | 256K | 2,624 | `6.45` (16 GB RAM swap-bound) | `0.29` | **64/64 exact** |

### 2. Inkling 2 Mini (`strata-inkling 0.1.83`, `Inkling-2-Mini-SQ-10.strata`, 9.75 GiB)

- **GPU kernel parity suite (`ink_hip_test`):** `OVERALL: PASS` on RX 580 `gfx803` (SF4 M=1/8/64, MX8 M=1/8/64, Paged Flash-SWA FP16 B=64, loop controller alias test; SF4 M=1 `83.6 GB/s` eff).
- **GGUF codec parity suite (`ink_hip_gguf_types_test`):** `ALL HIP GGUF TYPE TESTS PASSED` across all 16 tested quant types (`IQ2_XXS`, `IQ2_XS`, `IQ2_S`, `IQ3_S`, `IQ1_S`, `IQ3_XXS`, `Q2_0`, `IQ4_NL`, `IQ4_XS`, `Q4_0`, `Q8_0`, `Q2_K`, `Q3_K`, `Q4_K`, `Q5_K`, `Q6_K`).
- **Live `--selfcheck` (both native and hermetic `./run-strata-inkling.sh`):** `PASS backend=hip (AMD Radeon RX 580 Series (gfx803, 36 CUs, UMA=0, eff=8.00 GiB, chunk<=512, blasLt=0, hybrid=1))`.
- **Live greedy English generation (`--serve`, `temperature=0`, `--kv fp8`, no drafter):**
  - **RX 580 GPU vs `--cpu` reference:** **32/32 exact token match** (`5.88 tok/s` GPU vs `3.10 tok/s` CPU, 1.9x faster).
- **Live `--bench` (`--kv fp8`, `--draft off`):**
  - Default (`1.81 GiB` VRAM experts, 1K prompt / 256 gen): `31.7 tok/s` prefill, `4.1 tok/s` decode.
  - Tuned (`--vram-experts-gb 2.8 --ram-experts-gb 7.0`, 256 prompt / 128 gen): `31.1 tok/s` prefill, `5.1 tok/s` decode.

### 3. Experimental / compile-verified binaries included

- **`strata-q36` (`0.1.85`)**: Qwen 3.6 35B-A3B standalone (and compiled into `strata`: `./run-strata.sh --families` reports `qwen4exp qwen35moe`). Compiles cleanly and launches hermetically; not yet runtime-tested on a Qwen 3.6 GGUF.
- **`strata-flash-next` (`0.1.85`)**: Qwen 3.8 Flash-Next 80B-A3B (`-DSTRATA_GEOMETRY=flash_next`). Uses the same verified wave64 engine; requires 48-64 GB system RAM and is untested on this 16 GB desktop.

### 4. Hermetic launcher verification (`--inhibit-cache`)

All five bundled launchers (`run-strata.sh`, `run-strata-inkling.sh`, `run-strata-q36.sh`, `run-strata-flash-next.sh`, `run-strata-vision.sh`) verified cleanly with `lib/sys/ld-linux-x86-64.so.2 --inhibit-cache` (zero host library leaks), including a live RX 580 GPU `--selfcheck` through `./run-strata-inkling.sh`.
