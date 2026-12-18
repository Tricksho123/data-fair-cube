#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Réexporte le projet Godot (../rubik's-cubation) vers src/.
# Le preset d'export "Web" du projet Godot doit exister (export_presets.cfg).
DEFAULT_GODOT_PROJECT="../rubik's-cubation"
GODOT_PROJECT="${GODOT_PROJECT:-$DEFAULT_GODOT_PROJECT}"

if [[ -z "${GODOT_BIN:-}" ]]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="godot"
  elif [[ -x "$HOME/Téléchargements/Godot_v4.8-stable_linux.x86_64" ]]; then
    GODOT_BIN="$HOME/Téléchargements/Godot_v4.8-stable_linux.x86_64"
  else
    echo "Godot introuvable. Définissez GODOT_BIN=/chemin/vers/godot." >&2
    exit 1
  fi
fi

mkdir -p src
"$GODOT_BIN" --headless --path "$GODOT_PROJECT" --export-release "Web" "$(pwd)/src/index.html"

# En dev, df-dev-server ne proxifie que index.html : les assets de l'app sont
# servis par http-server sur http://localhost:3000 (build.sh réécrit cette URL).
# La balise base garantit que les URLs relatives chargées par Godot (index.wasm,
# index.pck...) pointent vers ces assets même si la page est ouverte sous /app
# sans slash final (iframe du serveur de dev, proxy data-fair...).
sed -i 's#<head>#<head>\n\t\t<base href="http://localhost:3000/">#' src/index.html
sed -i 's#<script src="index.js">#<script src="http://localhost:3000/index.js">#g' src/index.html
sed -i 's#src="index.png"#src="http://localhost:3000/index.png"#g' src/index.html
sed -i 's#href="favicon.svg"#href="http://localhost:3000/favicon.svg"#g' src/index.html
# Retire l'icône Godot générée au profit du favicon.svg de l'application
sed -i '/id="-gd-engine-icon"/d' src/index.html
sed -i 's#href="index.apple-touch-icon.png"#href="http://localhost:3000/index.apple-touch-icon.png"#g' src/index.html

# Contrat HTML data-fair : pas d'attribut lang sur <html> (posé par le proxy)
sed -i 's#<html lang="en">#<html>#g' src/index.html
# Titre du modèle au catalogue data-fair
sed -i "s#<title>rubik's cubation</title>#<title>Rubik's Cube</title>#g" src/index.html

echo "Export Godot importé dans src/."
