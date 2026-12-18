#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_SVG="${ROOT_DIR}/Resources/AppIcon/AppIcon.svg"
OUT_ICNS="${ROOT_DIR}/Resources/AppIcon/AppIcon.icns"

if [[ ! -f "${SRC_SVG}" ]]; then
    echo "Error: Missing ${SRC_SVG}" >&2
    exit 1
fi
if ! command -v rsvg-convert >/dev/null 2>&1; then
    echo "Error: rsvg-convert is required (brew install librsvg)." >&2
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

MASTER_PNG="${TMP_DIR}/master.png"
ICONSET="${TMP_DIR}/AppIcon.iconset"
mkdir -p "${ICONSET}"

rsvg-convert -w 1024 -h 1024 "${SRC_SVG}" -o "${MASTER_PNG}"
sips -s format png -z 16 16     "${MASTER_PNG}" --out "${ICONSET}/icon_16x16.png" >/dev/null
sips -s format png -z 32 32     "${MASTER_PNG}" --out "${ICONSET}/icon_16x16@2x.png" >/dev/null
sips -s format png -z 32 32     "${MASTER_PNG}" --out "${ICONSET}/icon_32x32.png" >/dev/null
sips -s format png -z 64 64     "${MASTER_PNG}" --out "${ICONSET}/icon_32x32@2x.png" >/dev/null
sips -s format png -z 128 128   "${MASTER_PNG}" --out "${ICONSET}/icon_128x128.png" >/dev/null
sips -s format png -z 256 256   "${MASTER_PNG}" --out "${ICONSET}/icon_128x128@2x.png" >/dev/null
sips -s format png -z 256 256   "${MASTER_PNG}" --out "${ICONSET}/icon_256x256.png" >/dev/null
sips -s format png -z 512 512   "${MASTER_PNG}" --out "${ICONSET}/icon_256x256@2x.png" >/dev/null
sips -s format png -z 512 512   "${MASTER_PNG}" --out "${ICONSET}/icon_512x512.png" >/dev/null
sips -s format png -z 1024 1024 "${MASTER_PNG}" --out "${ICONSET}/icon_512x512@2x.png" >/dev/null

python3 - "${ICONSET}" "${OUT_ICNS}" <<'PY'
import struct, sys
from pathlib import Path

iconset = Path(sys.argv[1])
out = Path(sys.argv[2])
mapping = [
    (b"icp4", "icon_16x16.png"),
    (b"ic11", "icon_16x16@2x.png"),
    (b"icp5", "icon_32x32.png"),
    (b"ic12", "icon_32x32@2x.png"),
    (b"ic07", "icon_128x128.png"),
    (b"ic13", "icon_128x128@2x.png"),
    (b"ic08", "icon_256x256.png"),
    (b"ic14", "icon_256x256@2x.png"),
    (b"ic09", "icon_512x512.png"),
    (b"ic10", "icon_512x512@2x.png"),
]
chunks = []
for ostype, fname in mapping:
    data = (iconset / fname).read_bytes()
    chunks.append(ostype + struct.pack(">I", 8 + len(data)) + data)
body = b"".join(chunks)
out.write_bytes(b"icns" + struct.pack(">I", 8 + len(body)) + body)
PY

echo "Built ${OUT_ICNS}"
