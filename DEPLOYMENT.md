# Déploiement de data-fair-cube (upload direct sur staging-koumoul.com)

Ce document regroupe tout ce qu'il faut pour construire l'application depuis
GitHub et l'uploader directement sur `staging-koumoul.com`, puis la déclarer
dans data-fair.

## 1. Récupérer et construire

- Dépôt GitHub : <https://github.com/Tricksho123/data-fair-cube> (branche `main`)
- Node.js : version 24 (voir `.nvmrc`), npm fourni avec Node
- Aucun accès Godot ni installation de Godot n'est nécessaire pour construire
  `dist/` : les fichiers exportés du projet Godot sont versionnés dans `src/`
  (dont `index.wasm`, `index.pck` et `index.js`). Le projet Godot source est
  aussi versionné dans `godot/` (pour d'éventuelles modifications).

```bash
git clone https://github.com/Tricksho123/data-fair-cube.git
cd data-fair-cube
npm ci

# Remplacer par l'URL publique finale choisie sur staging-koumoul.com.
# Le slash final est normalisé automatiquement.
APP_BASE_URL="https://staging-koumoul.com/apps/data-fair-cube/main/" npm run build
```

Le build crée le dossier `dist/`. **C'est le contenu de `dist/` qu'il faut
uploader** (pas `src/`), à la racine de l'URL fournie dans `APP_BASE_URL`.

`APP_BASE_URL` est obligatoire : `build.sh` l'écrit dans `dist/index.html`
(balise `<base>` et `<script src>`) pour que Godot charge ses assets depuis
l'URL publique. Si l'URL change, il faut refaire le build avec la nouvelle URL.

## 2. Contenu à uploader (`dist/`)

Tous les fichiers de `dist/` doivent être servis à la racine de l'URL :

- `index.html` — page d'entrée data-fair (contient `window.APPLICATION=%APPLICATION%;`)
- `index.js`, `index.wasm` (~32 Mo), `index.pck` — moteur et scène Godot
- `index.audio.worklet.js`, `index.audio.position.worklet.js`
- `index.png`, `index.icon.png`, `index.apple-touch-icon.png`, `favicon.svg`, `thumbnail.png`
- `config-schema.json` — formulaire de configuration data-fair

Contraintes d'hébergement :

- servir en **HTTPS** ;
- accepter un fichier de ~32 Mo (`index.wasm`) ;
- servir `.wasm` avec le type MIME `application/wasm` (ou au minimum ne pas
  renvoyer de HTML à la place ; ne pas réécrire les URLs inconnues vers
  `index.html`) ;
- aucun en-tête COOP/COEP n'est requis (l'export Godot est sans threads) ;
- CORS n'est pas nécessaire si `index.html` et les assets sont sur la même
  origine, mais autoriser `Access-Control-Allow-Origin: *` ne pose pas de souci ;
- ne pas modifier `index.html` après le build : le placeholder `%APPLICATION%`
  est remplacé par le proxy data-fair.

Conseil : utiliser une URL versionnée (par exemple
`https://staging-koumoul.com/apps/data-fair-cube/0.1.0/`) ou vider le cache du
CDN après un nouvel upload. `index.html` peut être servi sans cache long.

## 3. Vérifier l'upload

```bash
URL="https://staging-koumoul.com/apps/data-fair-cube/main/"

curl -I "${URL}index.html"
curl -I "${URL}index.wasm"
curl -s "${URL}config-schema.json" | head -c 200
curl -s "${URL}index.wasm" | xxd -l 4
# doit afficher : 00000000: 0061 736d   (signature WebAssembly)
curl -s "${URL}index.html" | grep -o 'window.APPLICATION=%APPLICATION%;'
```

## 4. Déclarer l'application dans data-fair staging

Instance : <https://staging-koumoul.com/data-fair>

- Organisation utilisée en dev : `jxKDdH3lR`
- Jeu de données de démonstration : `record-monde-3x3`
  (id `jg1ihwet1a0ernwe1yaiyy7m`)

Créer/configurer une application pointant vers l'URL où `dist/` a été uploadé
(par exemple `https://staging-koumoul.com/apps/data-fair-cube/main/`).
data-fair lit automatiquement :

- `index.html` : `application-name` = `data-fair-cube`, `description`,
  `df:vjsf=3`, `df:sync-config=true`, `df:sync-state=true`, `df:overflow=false`,
  `df:capture-delay=3` ;
- `config-schema.json` : formulaire de configuration avec
  - `datasets` : sélecteur du jeu de données ;
  - `tailleMax` : nombre maximum de lignes (1 à 10000, défaut 10000) ;
  - `colonnes` : correspondance des informations nommées (`prenom`, `nom`,
    `nationalite`, `temps`, `date`) vers les colonnes du jeu de données
    (défauts : `cubeur`, `cubeur`, `pays`, `temps`, `periode`) ;
  - `facettes` : contenu des 9 facettes de la face avant
    (`haut_gauche`, `haut_centre`, `haut_droite`, `milieu_gauche`,
    `milieu_centre`, `milieu_droite`, `bas_gauche`, `bas_centre`,
    `bas_droite`). Chaque facette accepte un nom de colonne du jeu de données
    ou une information nommée (`prenom`, `nom`, `nationalite`, `temps`,
    `date`) ; vide = facette masquée.

Côté navigateur, l'utilisateur final doit disposer de **WebGL2** (Chrome,
Firefox récent avec accélération matérielle activée). En l'absence de WebGL2,
Godot affiche un message d'erreur explicite.

## 5. Test local du build (facultatif)

```bash
APP_BASE_URL="http://localhost:8080/" npm run build
npx http-server dist -p 8080 --cors
# ouvrir http://localhost:8080/ (l'app a besoin de window.APPLICATION, donc
# utiliser plutôt le serveur de dev data-fair pour tester la configuration)
```
