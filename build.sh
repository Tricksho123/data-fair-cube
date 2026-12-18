#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# URL publique où sera servi dist/ (CDN, GitHub Pages, serveur statique...).
# Par défaut : jsDelivr pour le paquet npm data-fair-cube (attention : limite
# de 20 Mo par fichier sur jsDelivr, or index.wasm pèse ~32 Mo).
PKG_NAME=$(node -p "require('./package.json').name")
PKG_VERSION=$(node -p "require('./package.json').version")
MAJOR_MINOR=$(echo "$PKG_VERSION" | cut -d. -f1-2)
DEFAULT_BASE_URL="https://cdn.jsdelivr.net/npm/${PKG_NAME}@${MAJOR_MINOR}/dist/"

APP_BASE_URL="${1:-${APP_BASE_URL:-$DEFAULT_BASE_URL}}"
APP_BASE_URL="${APP_BASE_URL%/}/"

rm -rf dist
cp -rf src dist
sed -i "s#http://localhost:3000/#${APP_BASE_URL}#g" dist/index.html

echo "Build terminé dans dist/ (URL de base : ${APP_BASE_URL})"
