# Strata v0.2.37 Native gfx803 + Official Web UI Verification Summary

- **Date:** 2026-12-22
- **Machine:** Intel Core i5-6600 (4C/4T), 16 GB DDR4-2133 (15.06 GiB usable), Sapphire Nitro+ RX 580 8 GB (`gfx803`), Ubuntu 26.04, native zero-Docker ROCm 10.1 SDK + universal runtime.
- **Upstream tag:** `Niko1221/Strata` `v0.2.37` (`7c98495a367b`, Qwen 4 `strata 0.1.89`, `strata-q36 0.1.89`, Control `0.1.89`, App `0.2.37`; `strata-inkling 0.1.83`, `strata-flash-next 0.1.85`, and `strata-vision` had zero code changes upstream in 0.2.37).
- **Patches:**
  - `patches/strata-v0.2.37-gfx803.patch` (10 files, 222 diff lines; upstream absorbed `session.cpp`, `verify.cpp` deferred-GDN hunk, `prefill/gemm.cu`, `prefill/kernels.cu`, and 3 P2P macros in `strata_hip.h`; added 1 missing `STRATA_HIP_GFX906` guard around CUDA-only `ad102_qsa_gate_quantize` in `engine/src/core/verify.cpp:4508`).
  - `patches/strata-v0.2.37-gfx803-ui.patch` (10 files, 236 diff lines; re-anchored `setup.py` and `engine_component.py` around upstream `gfx1152` and bumped `control-runtime.mjs` versions to `0.1.89`).
- **Release bundles (`SHA256SUMS-0237.txt`):**
  - `strata-v0.2.37-gfx803-linux-x86_64.tar.gz` (297 MB): `38e7cf0eb8b54447c120a73845a617baf3f418f1111952f43e02adfa64178f70`
  - `strata-v0.2.37-gfx803-ui-addon-linux-x86_64.tar.gz` (146 MB): `933f47ad6048079a430441fe39c9b867c64d28796841283c1106bf7bc1ab4293`

## Speed and Parity Comparison: Strata `v0.2.37` (`0.1.89`) vs `v0.2.35` (`0.1.85`)

Identical benchmark script, prompts, flags (`GSQ-RCO-IQ3_S` + `blk.40` MTP, `--resident-experts`, `--spec 4 --lookup-max-t 8 --lookup-chain 2 --spec-min-p 0.5 --kv int8 --prefill 2048 --vram-reserve-mib 576 --ple-row-cache 262144`, `STRATA_VERIFY_ASYNC_LAUNCH=1`, `0` SSD blob reads during decode):

| Benchmark | Context | `v0.2.35` Slots | `v0.2.37` Slots | `v0.2.35` Decode | `v0.2.37` Decode | `v0.2.35` Prefill | `v0.2.37` Prefill | Parity |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| `det64_32k` (64 tok, temp 0) | 32K | 2,798 | **2,982 (+184)** | 23.84 | 18.63 cold / 20.62 warm | 7.92 | 5.49 / 11.56 | **64/64 exact** |
| `pel32k_def` (4,096 tok, temp 0.3) | 32K | 2,798 | **2,982 (+184)** | 31.53 | **34.26 (+8.7%)** | 25.89 | 8.43 (short prompt) | `rc=0`, 0 hangs |
| `pel32k_scost` (`STRATA_SPEC_COST=1`) | 32K | 2,798 | **2,982 (+184)** | 29.61 | 28.21 | 12.24 | **27.22** | `rc=0`, 0 hangs |
| `prose1k_98k` (256 tok, temp 0) | 98K | 2,119 | **3,039 (+920)** | 20.78 | 16.92 (`tpr` 1.46 vs 1.72) | 56.90 | **164.49 (2.89x)** | clean |
| `code1k_98k` (256 tok, temp 0) | 98K | 2,119 | **3,039 (+920)** | 16.87 | **26.39 (+56.4%)** | 113.95 | **168.93 (+48.2%)** | clean |
| `code8k_98k` (256 tok, temp 0) | 98K | 2,119 | **3,039 (+920)** | 20.15 | **22.74 (+12.9%)** | 173.24 | **227.24 (+31.2%)** | clean |
| `det64_256k_kv` (`--kv-resident 20480`) | 256K | 2,624 | **2,807 (+183)** | 6.45 | **6.87 (+6.5%)** | 0.29 | 1.42 | **64/64 exact** |

### Why 98K context jumped so sharply in v0.2.37

1. **Universal Auto KV-Spill (`STRATA_KV_AUTO_RESIDENT`):** at 98K context on the 8 GB RX 580, v0.2.37 automatically set `--kv-resident 16384 of 98304` (`partial_cliff_recovery`), freeing **0.80 GiB of VRAM** and lifting VRAM expert slots from **2,119 to 3,039 (+920 slots, +43%)** at 0.97 GiB pinned host RAM. Disable with `STRATA_KV_AUTO_RESIDENT=0` if 16 GB system RAM is tight.
2. **Auto layer-major `pp-pool` prefill:** automatically enabled for spilled experts on `code8k_98k` (`7,999` tokens in 1 super-chunk, `7,646` streamed blobs by DMA), lifting 8K prompt reading from **173.24 to 227.24 tok/s (+31.2%)** and 1K prompt reading to **164.49 to 168.93 tok/s** (up to **2.89x** over v0.2.35).
3. **32K VRAM headroom:** tighter post-cache reserve gave +184 more VRAM expert slots (`2,798 -> 2,982`), lifting the 4,096-token pelican stress run from **31.53 to 34.26 tok/s (+8.7%)**.

## Hermetic Runtime & UI Verification (`env -i PATH=/usr/bin:/bin`)

- `./runtime/run-strata.sh --version` -> `strata 0.1.89`
- `./runtime/run-strata.sh --families` -> `qwen4exp qwen35moe`
- `./start-strata-ui.sh` under `env -i PATH=/usr/bin:/bin`: server ready in 1 s, `/` HTTP `200`, `/api/health` HTTP `200`, `/api/native` returned `"available": true`, `"version": "0.1.89"`, hardware detected as `Ellesmere [Radeon RX 470/480/570/570X/580/580X/590]`, and Control commands (`drafting plan`, `models list`, `components engine`) exited `0` in `0.1 to 0.2 s`.

## Real-World Agentic Endurance Proof: 2-Hour OpenCode + Inkscape Vector Design Session

To test long-context tool calling, sustained stability, and Elastic CPU Vision on real work (not just synthetic benchmarks), we served `strata 0.1.89` (`GSQ-RCO-IQ3_S` + `blk.40` MTP, `--max-context 98304 --kv int8 --prefill 2048 --spec 4 --lookup-max-t 12 --lookup-chain 2 --vision`, 3,037 VRAM expert slots) over the LAN from the RX 580 8 GB + i5-6600 + 16 GB RAM box and drove an autonomous **OpenCode** agent session on a separate laptop with shell, Python, and Inkscape 1.4.3 access to generate, visually inspect, and QA a complete multi-file vector graphics package end to end:

| Metric | Measured Result (`live_0237_server.log`) |
|---|---|
| Autonomous tool-calling turns | **117 consecutive turns** (`117/117` clean `stop, cancel=False`, **0 crashes, 0 OOMs, 0 errors**) |
| Duration | **118 min wall clock** (`113.8 min` active inference time) |
| Total tokens generated | **180,422 tokens** (median `533` tok/turn, longest single turn `14,059` tokens) |
| Sustained decode speed | **30.2 tok/s median** (`30.0 tok/s` mean, **37.1 tok/s peak** across 117 turns; `30.5 tok/s` mean on 300+ tok turns) |
| Peak prompt context reached | **64,483 prompt tokens** inside the 96K (`98,304`) window |
| GPU expert cache hit rate | **88.6% median** (**93.2% peak**, only **7.3% median** routed experts over PCIe) |
| Live visual QA (Elastic CPU Vision) | **32 images inspected** across 10 automatic `strata-vision` CPU start/stop cycles (`3.1 to 10.7 s` load, auto-unload after 15 s idle, **0 VRAM cost**) |
| Deliverables produced | **17 outline-converted SVGs**, **13 Inkscape PNG exports** (up to 3200 px wide and 2400x1600 sheets), documentation, and passing automated XML/bounds/contrast QA suite |
