# Strata v0.2.36 Official Web UI + Control 0.1.87 on AMD Polaris (`gfx803`)

Release `v0.4.0` adds Strata's own official browser-hosted web UI (`App 0.2.36` + `Control 0.1.87`) on top of the verified `v0.2.35` Polaris `gfx803` engines (upstream `v0.2.36` had zero code changes in `Qwen4`, `Inkling-2-Mini`, `Qwen3.6`, and `Flash-Next`).

## Hardware & Environment

- **GPU:** Sapphire Nitro+ AMD Radeon RX 580 8 GB (`gfx803`, PCIe 3.0 x16)
- **CPU / RAM:** Intel Core i5-6600 (4 cores / 4 threads), 16 GB DDR4-2133 (`15.06 GiB` usable)
- **OS:** Ubuntu 26.04, stock `amdgpu` + `kfd` kernel drivers (no Docker, no system ROCm, no host Node/Python needed)

## What Is Bundled

- **All-in-one bundle (`strata-v0.2.36-gfx803-linux-x86_64.tar.gz`, 288 MB):**
  - `start-strata-ui.sh` (1-command launcher; opens `http://127.0.0.1:8791/` automatically)
  - `host/` (Strata `0.2.36` built React frontend + zero-dependency Node server)
  - `node/` (bundled Node.js `v24.12.0` Linux x64)
  - `control/` (patched Strata Control `0.1.87` + bundled CPython `3.12.15` + hash-locked wheels)
  - `components/` (3 schema-2 `engine-component.json` wrappers for `strata-engine`, `strata-q4-lite`, and `strata-inkling` that invoke `runtime/` with zero ROCm library duplication)
  - `runtime/` (Strata `0.2.35` Polaris `gfx803` engines + ROCm `10.1` runtime + bundled `ld-linux` / glibc)
- **UI add-on (`strata-v0.2.36-gfx803-ui-addon-linux-x86_64.tar.gz`, 139 MB):**
  - Same UI + Control + Node + component wrappers without `runtime/`, for users who already extracted `v0.3.0`.

## Patch Summary (`patches/strata-v0.2.36-gfx803-ui.patch`, 10 files, 228 diff lines)

1. **Polaris (`gfx803`) GPU detection & engine resolution:** `setup.py`, `tools/strata_mcp.py`, `strata_control/engine_component.py`, `strata_control/qwen4_fit.py`, `strata_control/qwen4_family.py`, and `app/host/server/bundled-engine.mjs` recognize RX 470 / 480 / 570 / 580 / 590 (`gfx803`) cleanly (`"problem": null`, `"usable": true`, `"backend": "hip"`).
2. **Polaris drafting defaults:** `strata_control/qwen4_fit.py` (`HIP_SPILL_PLAIN_OFF_ARCHS`) and `strata_control/drafting.py` (`QWEN4_SLOWER_ARCHS`) keep built-in `blk.40` MTP drafting enabled by default instead of wave32 DFlash2.
3. **Clean gating for unported wave32 models:** `strata_control/nemochonk_family.py` and `tools/strata_mcp.py` mark `Mistral 5 NemoChonk`, `Tencent Hy4-Flash`, and `Ling-3.2-Air` as unavailable on `gfx803` so users do not download 47 to 120 GB without a `gfx803` engine.
4. **Upstream updater guard:** `app/host/server/control-runtime.mjs` prevents upstream `strata update` from pulling unpatched Control / RDNA2+ binaries over the Polaris build while keeping Hugging Face and ModelScope model downloads enabled.
5. **Atomic split write fix:** `control/tools/qwen4_split_gguf.py` now writes to `*.tmp` and atomically renames on completion (`os.replace`), fixing an upstream Strata bug where cancelling mid-split left a truncated `trunk40-*.gguf` that broke subsequent retries.

## Live Verification on RX 580 8 GB

- **Hermetic `env -i` boot test (`PATH=/usr/bin:/bin` only):** server ready in `1.0 s`, all frontend assets HTTP `200`, `/api/native` returned `AMD Radeon RX 470 / 480 / 570 / 580 / 590 (Polaris, gfx803)` with all 3 engine slots usable (`strata-engine 0.1.85`, `strata-q4-lite 0.1.85`, `strata-inkling 0.1.83`).
- **Live `amdgpu` Monitor telemetry (`/api/monitor`):** reads real card sensors (`38 C` idle -> `49 C` under Qwen 4, VRAM `0.23 GB` -> `7.5 / 8 GB`, power `33.6 W` -> `51.3 W` / `160 W` cap, fan `0%` -> `18%`, clock `300 MHz` -> `1300 MHz`, PCIe `Gen 3 x16`).
- **Inkling-2-Mini `SQ-10` (adopt + load + chat through UI):** auto-detected local `.strata` file, loaded in `18 s` (`6.31 GB` VRAM, zero SSD paging), served live `/v1/chat/completions`.
- **Qwen 4 35B-A3B `GSQ-RCO-IQ3_S` (live UI chat + Monitor, 32K context, `blk.40` MTP, `--resident-experts`):**
  - `2,765` experts cached in VRAM (`7.5 / 8 GB`), `9.21 GiB` pinned RAM complement (`13.4 / 15 GB` system RAM), **0 SSD blob reads**.
  - Full 749-token coding response in Strata Chat UI (`results/0236-ui/ui-chat-rx580.png`): **`27.7 tok/s` average decode** (peaking at **`36.6 tok/s`** mid-stream), `32 tok/s` prefill, `30.6 s` total.
  - Monitor screenshot: `results/0236-ui/ui-monitor-rx580.png`.
