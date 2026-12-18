#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# URL publique où sera servi dist/ (chemin d'upload direct sur staging-koumoul.com
# ou tout autre hébergement statique). Obligatoire : elle est écrite dans
# dist/index.html pour que Godot charge index.wasm, index.pck et les autres assets.
APP_BASE_URL="${1:-${APP_BASE_URL:-}}"
if [[ -z "$APP_BASE_URL" ]]; then
  echo "APP_BASE_URL est obligatoire, par exemple :" >&2
  echo "  APP_BASE_URL=\"https://staging-koumoul.com/apps/data-fair-cube/main/\" npm run build" >&2
  exit 1
fi
APP_BASE_URL="${APP_BASE_URL%/}/"

rm -rf dist
cp -rf src dist
sed -i "s#http://localhost:3000/#${APP_BASE_URL}#g" dist/index.html

echo "Build terminé dans dist/ (URL de base : ${APP_BASE_URL})"
echo "Uploadez tout le contenu de dist/ à la racine de cette URL."
