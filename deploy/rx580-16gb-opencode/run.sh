#!/usr/bin/env bash
# Strata (gfx803) + Qwen4-35B-A3B GSQ-RCO IQ3_S em container sem saída para a internet.
# Variáveis: BUNDLE_DIR (bundle v0.5.0 extraído), MODEL_DIR (modelo preparado), PLE_FILE (tabela n-gram Q8_0), STATE_DIR (logs).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$HERE/local.env" ] && . "$HERE/local.env"
: "${BUNDLE_DIR:?defina BUNDLE_DIR em local.env}" "${MODEL_DIR:?defina MODEL_DIR em local.env}" "${PLE_FILE:?defina PLE_FILE em local.env}"
STATE_DIR="${STATE_DIR:-$HERE/state}"; NAME="${NAME:-strata-rx580}"; SUBNET="${SUBNET:-172.30.80.0/24}"; IP="${IP:-172.30.80.2}"
mkdir -p "$STATE_DIR"
# Só a Polaris entra no container; uma iGPU AMD fica de fora.
RENDER="${RENDER:-}"
if [ -z "$RENDER" ]; then
  for d in /sys/class/drm/renderD*; do
    case "$(cat "$d/device/device" 2>/dev/null)" in 0x67df|0x6fdf) RENDER="/dev/dri/$(basename "$d")"; break;; esac
  done
fi
[ -n "$RENDER" ] || { echo "Nenhuma RX 470/480/570/580/590 encontrada" >&2; exit 1; }
docker network inspect "$NAME" >/dev/null 2>&1 || docker network create --internal --subnet "$SUBNET" "$NAME" >/dev/null
docker rm -f "$NAME" >/dev/null 2>&1 || true
exec docker run --rm --name "$NAME" --network "$NAME" --ip "$IP" \
  --read-only --cap-drop ALL --security-opt no-new-privileges --user "$(id -u):$(id -g)" \
  --group-add "$(getent group render | cut -d: -f3)" --group-add "$(getent group video | cut -d: -f3)" \
  --device /dev/kfd --device "$RENDER" --ulimit memlock=-1 --shm-size 1g --tmpfs /tmp:size=2g \
  -e HOME=/state -e PYTHONDONTWRITEBYTECODE=1 -e PYTHONPATH=/opt/strata/control -w /opt/strata/control \
  -v "$BUNDLE_DIR":/opt/strata:ro -v "$MODEL_DIR":/model:ro -v "$PLE_FILE":/ple.gguf:ro \
  -v "$HERE/config.json":/config.json:ro -v "$STATE_DIR":/state ubuntu:24.04 \
  /opt/strata/control/python/bin/python3 serve/server.py --engine strata --config /config.json --host 0.0.0.0 --port 8080 --no-api-key
