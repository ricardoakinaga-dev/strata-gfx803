#!/usr/bin/env bash
# Distro-independent native launcher for strata-gfx803 (no Docker, no system ROCm, no host glibc >= 2.43 needed).
# Uses bundled lib/sys/ld-linux-x86-64.so.2 when present; falls back to LD_LIBRARY_PATH otherwise.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RT="${RUNTIME_DIR:-$DIR}"
BIN="${STRATA_BIN:-$DIR/bin/strata}"
export ROCBLAS_TENSILE_LIBPATH="$RT/lib/rocblas/library/gfx803"
export STRATA_ARENA_PIN_GIB="${STRATA_ARENA_PIN_GIB:-none}"
if [ -x "$RT/lib/sys/ld-linux-x86-64.so.2" ]; then
  LP="$RT/lib:$RT/lib/llvm/lib:$RT/lib/rocm_sysdeps/lib:$RT/lib/sys"
  exec "$RT/lib/sys/ld-linux-x86-64.so.2" --inhibit-cache --library-path "$LP" "$BIN" "$@"
fi
export LD_LIBRARY_PATH="$RT/lib:$RT/lib/llvm/lib:$RT/lib/rocm_sysdeps/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$BIN" "$@"
