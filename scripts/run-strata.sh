#!/usr/bin/env bash
# Native launcher for strata-gfx803 (no Docker, no system ROCm required).
# Expects bin/strata and lib/ in the same directory (or set RUNTIME_DIR / STRATA_BIN).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RT="${RUNTIME_DIR:-$DIR}"
BIN="${STRATA_BIN:-$DIR/bin/strata}"
export LD_LIBRARY_PATH="$RT/lib:$RT/lib/llvm/lib:$RT/lib/rocm_sysdeps/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export ROCBLAS_TENSILE_LIBPATH="$RT/lib/rocblas/library/gfx803"
export STRATA_ARENA_PIN_GIB="${STRATA_ARENA_PIN_GIB:-none}"
exec "$BIN" "$@"
