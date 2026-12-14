#!/usr/bin/env bash
# Extract only the 332 MB standalone gfx803 ROCm runtime (12 .so libs + 11 MB gfx803 rocBLAS Tensile)
# from a Schaka/rocm-gfx803 Docker image so Docker can be removed afterwards.
# Usage: ./scripts/extract-runtime.sh [IMAGE] [OUT_DIR]
set -euo pipefail
IMG="${1:-ghcr.io/schaka/rocm-rocblas-builder:gfx803-rocm10.1}"
OUT="${2:-./rocm-gfx803-runtime}"
mkdir -p "$OUT/lib/llvm/lib" "$OUT/lib/rocm_sysdeps/lib" "$OUT/lib/rocblas/library"
OUT_ABS="$(cd "$OUT" && pwd)"

docker run --rm --entrypoint /bin/bash -v "$OUT_ABS:/out" "$IMG" -c '
set -e
SRC=/opt/rocm/core-10.1/lib
for pat in \
  libamdhip64.so libamdhip64.so.7 libamdhip64.so.7.* \
  libhsa-runtime64.so libhsa-runtime64.so.1 libhsa-runtime64.so.1.* \
  libhipblas.so libhipblas.so.3 libhipblas.so.3.* \
  librocblas.so librocblas.so.5 librocblas.so.5.* \
  librocsolver.so librocsolver.so.0 librocsolver.so.0.* \
  libamd_comgr.so libamd_comgr.so.3 libamd_comgr.so.3.* \
  librocprofiler-register.so librocprofiler-register.so.0 librocprofiler-register.so.0.* \
  libroctx64.so libroctx64.so.4 libroctx64.so.4.*; do
  for f in $SRC/$pat; do
    if [ -e "$f" ] || [ -L "$f" ]; then cp -a "$f" /out/lib/; fi
  done
done
cp -a "$SRC"/llvm/lib/libLLVM.so* "$SRC"/llvm/lib/libclang-cpp.so* /out/lib/llvm/lib/
cp -a "$SRC"/rocm_sysdeps/lib/librocm_sysdeps_z.so* "$SRC"/rocm_sysdeps/lib/librocm_sysdeps_zstd.so* /out/lib/rocm_sysdeps/lib/
cp -a "$SRC"/rocblas/library/gfx803 /out/lib/rocblas/library/
'
du -sh "$OUT_ABS"
