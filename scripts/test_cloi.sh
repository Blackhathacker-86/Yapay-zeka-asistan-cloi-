#!/usr/bin/env bash
# Cloi'nin beynini bilgisayardan test eder (iPhone'a kurmadan önce API anahtarını denemek için).
# Kullanım:
#   export ANTHROPIC_API_KEY="sk-ant-..."
#   ./scripts/test_cloi.sh "Yarın sabah 8'de annemi aramayı hatırlat"
# Gerekenler: curl, jq
set -euo pipefail

if [ -z "${ANTHROPIC_API_KEY:-}" ]; then
  echo "Önce API anahtarını ayarla: export ANTHROPIC_API_KEY=\"sk-ant-...\"" >&2
  exit 1
fi

DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOYLENEN="${1:-Merhaba Cloi, kendini tanıt}"
SIMDI="$(date '+%Y-%m-%d %H:%M, %A')"

BODY=$(jq \
  --rawfile sys "$DIR/cloi/system_prompt.txt" \
  --arg msg "Şu an: $SIMDI
Geçmiş: (boş)
Kullanıcı: $SOYLENEN" \
  '.system = $sys | .messages = [{"role":"user","content":$msg}]' \
  "$DIR/cloi/request_body.json")

RESP=$(curl -sS https://api.anthropic.com/v1/messages \
  -H "Content-Type: application/json" \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "anthropic-version: 2026-10-21" \
  -H "anthropic-beta: server-side-fallback-2026-07-01" \
  -d "$BODY")

if [ "$(echo "$RESP" | jq -r '.type')" = "error" ]; then
  echo "API hatası:" >&2
  echo "$RESP" | jq . >&2
  exit 1
fi

if [ "$(echo "$RESP" | jq -r '.stop_reason')" = "refusal" ]; then
  echo "Cloi bu isteği yanıtlamadı (refusal)." >&2
  exit 1
fi

# Yanıtta önce düşünme blokları olabilir; sadece "text" bloğunu al.
TEXT=$(echo "$RESP" | jq -r '[.content[] | select(.type == "text") | .text] | last')
# Olası ``` işaretlerini temizleyip JSON olarak göster
echo "$TEXT" | sed -e 's/^```json//' -e 's/^```//' | jq . || echo "$TEXT"
