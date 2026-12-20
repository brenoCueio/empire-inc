#!/usr/bin/env bash
# Publica na experiência de TESTE pelo Open Cloud (usado pelo CI). Nunca na produção.
# Precisa: deploy/places.json (test.placeId) e a variável EMPIRE_TEST_API_KEY.
set -euo pipefail
cd "$(dirname "$0")/.."
PLACE_ID=$(python3 -c "import json;print(json.load(open('deploy/places.json'))['test']['placeId'])")
PROD_ID=$(python3 -c "import json;print(json.load(open('deploy/places.json'))['prod']['placeId'])")
if [ "$PLACE_ID" = "0" ]; then echo "test.placeId vazio em deploy/places.json: nada publicado."; exit 0; fi
if [ "$PLACE_ID" = "$PROD_ID" ]; then echo "Bloqueado: alvo de teste igual à produção."; exit 1; fi
: "${EMPIRE_TEST_API_KEY:?defina EMPIRE_TEST_API_KEY}"
mkdir -p build
rojo build default.project.json -o build/EmpireInc.rbxl
RESPONSE=$(curl --silent --show-error --fail-with-body --request PATCH \
  "https://apis.roblox.com/assets/v1/assets/$PLACE_ID" \
  --header "x-api-key: $EMPIRE_TEST_API_KEY" \
  --form-string "request={\"assetId\": $PLACE_ID, \"assetType\": \"Place\", \"published\": true}" \
  --form "fileContent=@build/EmpireInc.rbxl;type=application/octet-stream")
OPERATION=$(python3 -c "import json,sys;print(json.loads(sys.argv[1])['path'])" "$RESPONSE")
for _ in $(seq 1 30); do
  sleep 2
  STATUS=$(curl --silent --show-error "https://apis.roblox.com/assets/v1/$OPERATION" --header "x-api-key: $EMPIRE_TEST_API_KEY")
  DONE=$(python3 -c "import json,sys;d=json.loads(sys.argv[1]);print('error' if d.get('error') else ('yes' if d.get('done') else 'no'))" "$STATUS")
  if [ "$DONE" = "error" ]; then echo "$STATUS"; exit 1; fi
  if [ "$DONE" = "yes" ]; then echo "Publicado na experiência de TESTE."; exit 0; fi
done
echo "A publicação não terminou em 60 s; confira no Creator Hub."
