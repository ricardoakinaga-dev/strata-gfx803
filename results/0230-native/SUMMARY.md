# Strata `v0.2.30` (`engine 0.1.79`) Native Runtime Results (2026-12-13 / 2026-12-14)

Hardware: Intel Core i5-6600 (4 cores), 16 GB DDR4-2133 (15,421 MiB usable RAM), Sapphire Nitro+ RX 580 8 GB (GDDR5, PCIe 3.0 x16), Ubuntu 26.04.1 (glibc 2.43), stock kernel `amdgpu` + `kfd`. Zero Docker; all runs used the extracted **332 MB** standalone runtime (`120 MB` `.tar.gz`).

## 1. Interleaved A/B: `0.2.29` (`0.1.77`) vs `0.2.30` (`0.1.79`)

`GSQ-RCO IQ3_S`, 64K window, `--kv int8`, `--prefill 4096`, 256 new tokens, 3 fresh starts each in ABA order, desktop GUI active (`233 to 260 MiB` idle VRAM).

| Workload | `0.2.29` Decode Median (3 runs) | `0.2.30` Decode Median (3 runs) | Cache Slots (`29`/`30`) | Token Parity |
|---|---:|---:|---:|---|
| `prose1k` (`--spec 2`) | **19.58 tok/s** (16.97 / 19.58 / 20.95) | **20.65 tok/s** (20.65 / 21.18 / 20.30) | 3,266 / 3,266 | 144/256 (adaptive cache) |
| `code1k` (`--spec 2`) | **27.18 tok/s** (22.37 / 30.14 / 27.18) | **29.21 tok/s** (27.68 / 29.21 / 29.58) | 3,266 / 3,266 | **256/256 identical** |
| `mtp_prose1k` (`blk.40`, `--spec 3`) | **25.21 tok/s** (25.53 / 25.21 / 25.20) | **26.32 tok/s** (26.64 / 26.32 / 25.22) | 2,639 / 2,639 | **256/256 identical** |
| `mtp_code8k` (`blk.40`, `--spec 3`) | **20.54 tok/s** (9.17 / 20.54 / 29.99) | **25.15 tok/s** (25.15 / 11.07 / 28.73) | 2,639 / 2,639 | **256/256 identical** |

- Underlying GPU compute time is flat (`code1k` `wait for rings`: `40.445 ms/round` on `0.2.29` vs `40.252-40.314 ms/round` on `0.2.30`).
- `UD-Q2_K_XL` greedy check on `v0.2.30`: **64/64 exact token match** at `21.80 tok/s`.

## 2. Memory & DMA Tuning at 96K (`v0.2.30`, Headless `13.4 MiB` Idle VRAM)

`GSQ-RCO IQ3_S`, `--max-context 98304`, `--vram-reserve-mib 576`, `--prefill 2048`, `blk.40` MTP (`--spec 3 --spec-min-p 0.5`), `--kv int8`, `prose1k`.

| Arm | Key Flags / Env | Exit | GPU Slots | Free VRAM | Peak RAM | Prefill | Decode | Note |
|---|---|---:|---:|---:|---:|---:|---:|---|
| `A` / `B` | `--resident-experts` (default `STRATA_PIN_GUARD=1`) | 139 | 2,127 / 2,863 | - | 11.6 GiB | - | - | Segfault: paced path calls `cudaHostRegister` (crashes Polaris 40-bit VA). |
| `C` | `STRATA_ARENA_LOCK=0` + `draft_vocab_en.bin` | 0 | 2,127 | 610 MiB | 15,091 MiB | 111.7 tok/s | 20.01 tok/s | Draft head cut **170.3 -> 64.9 MiB** (+105 MiB VRAM). |
| `A4` | **`--resident-experts` + `draft_vocab_en.bin` + `STRATA_PIN_GUARD=0` + `STRATA_RESIDENT_HEADROOM_GIB=1.5`** | **0** | **2,127** | **610 MiB** | **14,090 MiB** | **122.17 tok/s** | **22.75 tok/s** (256 tok) | **10.45 GiB `hipHostMalloc` complement, 0 file reads, 6,532/6,532 experts by hardware DMA.** |
| `B4` | Arm A4 + `--kv-resident 16384` | 0 | 2,863 | 608 MiB | 14,272 MiB | 118.07 tok/s | 4.29 tok/s (256 tok) | Runs cleanly, but Polaris PCIe UVA KV reads slow decode; keep KV in VRAM. |

## 3. Six-Hour Continuous OpenAI Server Stress Test (`v0.2.30`, 96K + MTP + Elastic CPU Vision)

- **Uptime:** **6 h 20 m**, **0 crashes, 0 restarts, 0 watchdog timeouts, 0 OOMs**.
- **Workload:** **245** completed agent turns (246 incl. initial smoke check), **477,265** generated tokens (median 610 / turn, max 16,384), **20** elastic CPU `strata-vision` wake/unload cycles (median `5.7 s` cold start, `3.0 to 10.9 s`), peak **66,082** prompt tokens.
- **Speed & cache:** **median 26.25 tok/s** decode (mean `26.40`, min `21.80`, max `35.70` tok/s), **84.2%** median GPU expert cache hit (`73.8%` to `90.4%`) + **12.2%** median routed experts over PCIe hardware DMA (`7.1%` to `20.1%`).
- **End-of-session memory:** **1,068 MiB RAM** available, **823 MiB VRAM** free (`2,121` GPU slots at serve start, `847 MiB` free VRAM at idle).
