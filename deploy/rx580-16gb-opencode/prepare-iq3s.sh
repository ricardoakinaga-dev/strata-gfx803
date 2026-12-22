#!/usr/bin/env bash
# Prepara o GSQ-RCO IQ3_S para o Strata (trunk, pack, perfil neutro, MTP), em container sem rede.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; [ -f "$HERE/local.env" ] && . "$HERE/local.env"
G="${MODEL_DIR:?defina MODEL_DIR em local.env}"; B="${BUNDLE_DIR:?defina BUNDLE_DIR em local.env}"
docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges --user "$(id -u):$(id -g)" --tmpfs /tmp -e HOME=/tmp -e PYTHONDONTWRITEBYTECODE=1 \
  -v "$B":/opt/strata:ro -v "$G":/m ubuntu:24.04 bash -ec '
  PY=/opt/strata/control/python/bin/python3; T=/opt/strata/control/tools; S=/m/Qwen4-35B-A3B-GSQ-RCO-IQ3_S-00001-of-00002.gguf
  $PY $T/qwen4_mtp_rt.py --gguf $S --out /m/mtp-rt --experts native & A=$!
  $PY $T/qwen4_split_gguf.py --gguf $S --out /m/trunk40.gguf
  $PY $T/iq_pack.py --gguf /m/trunk40.gguf --out /m/pack --compat-bf16
  $PY $T/make_profile.py --no-base --n-layer 40 --n-expert 256 --out /m/expert-profile.bin
  wait $A'
ls -la "$G" "$G/pack" "$G/mtp-rt"
