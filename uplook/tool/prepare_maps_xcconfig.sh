#!/bin/sh
# .env の GOOGLE_MAPS_API_KEY を、git 管理外の xcconfig へ渡す。キーは表示しない。
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/.env"
OUT_FILE="$ROOT/.dart_tool/maps.xcconfig"
mkdir -p "$ROOT/.dart_tool"
KEY=""
if [ -f "$ENV_FILE" ]; then
  KEY="$(awk -F= '/^GOOGLE_MAPS_API_KEY=/{sub(/\r$/, "", $2); print $2; exit}' "$ENV_FILE")"
fi
printf 'GOOGLE_MAPS_API_KEY=%s\n' "$KEY" > "$OUT_FILE"
