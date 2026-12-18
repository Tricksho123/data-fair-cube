# data-fair-cube

Application [data-fair](https://github.com/data-fair) de visualisation 3D des records du monde du Rubik's Cube.

C'est un projet **Godot 4.8** (scène 3D, cube animé et labels 3D) exporté pour le **Web** (WebAssembly + WebGL 2) et empaqueté comme une application data-fair statique.

Le projet Godot source se trouve dans `godot/` (versionné dans ce dépôt).
Le dossier `../rubik's-cubation` reste le dossier de travail local d'origine ;
`import-godot.sh` accepte `GODOT_PROJECT=...` pour cibler un autre dossier.

## Fonctionnement

- `src/index.html` est l'`index.html` généré par l'export Web de Godot, complété par le contrat data-fair :
  - `window.APPLICATION = %APPLICATION%;` (remplacé par le proxy data-fair) ;
  - métadonnées `application-name`, `description`, `df:vjsf=3`, `df:sync-config`, `df:sync-state`, `df:overflow`, `df:capture-delay` ;
  - renderer `gl_compatibility` forcé sur Web (WebGL 2) et export **sans threads** (pas d'en-têtes COOP/COEP requis).
- Le script Godot `node_3d.gd` lit `window.APPLICATION.configuration` via `JavaScriptBridge` :
  - récupère `datasets[0].href` (et `tailleMax`, défaut 10000) et appelle `<href>/lines?size=...` ;
  - mappe les colonnes du jeu de données vers les informations affichées sur le cube via `colonnes.prenom`, `colonnes.nom`, `colonnes.nationalite`, `colonnes.temps` et `colonnes.date` (valeurs par défaut : `cubeur`, `cubeur`, `pays`, `temps`, `periode`) ;
  - choisit le contenu de chacune des 9 facettes de la face avant via `facettes.haut_gauche`, `facettes.haut_centre`, `facettes.haut_droite`, `facettes.milieu_gauche`, `facettes.milieu_centre`, `facettes.milieu_droite`, `facettes.bas_gauche`, `facettes.bas_centre` et `facettes.bas_droite` (nom d'une colonne du jeu de données ou information nommée `prenom`, `nom`, `nationalite`, `temps`, `date` ; vide pour masquer) ;
  - écoute les messages `set-config` pour recharger la configuration à chaud (mode brouillon) ;
  - synchronise le cubeur courant dans le paramètre d'URL `cubeur` (`df:sync-state`) ;
  - appelle `window.triggerCapture(false)` une fois le rendu prêt (captures/miniatures data-fair) ;
  - signale les erreurs à `<APPLICATION.href>/error`.
- `src/config-schema.json` décrit le formulaire de configuration (sélecteur de jeu de données + `tailleMax` + correspondance des colonnes + contenu des 9 facettes du cube).
- `src/favicon.svg` et `src/thumbnail.png` sont les fichiers publics attendus par data-fair.

## Développement

```bash
npm install
npm run dev
```

- `dev-app` sert `src/` sur <http://localhost:3000> ;
- `df-dev-server` expose l'application sur <http://localhost:5888> en injectant `window.APPLICATION` depuis `.dev-config.json` (fichier local, non versionné).

`.env` et `.dev-config.json` sont configurés pour l'instance de staging (`https://staging-koumoul.com/data-fair`) et le jeu de données `record-monde-3x3`. Pour changer d'instance, modifier ces deux fichiers locaux.

## Réexporter le projet Godot

Après une modification dans `godot/` (scène, script, assets) :

```bash
./import-godot.sh
```

Le script lance l'export Web Godot vers `src/` puis réécrit les URLs des assets vers `http://localhost:3000` pour le mode dev (et retire l'icône Godot générée, sans `lang` sur `<html>`).

Prérequis : Godot 4.8 avec les templates d'export Web installés (`web_release.zip`, `web_nothreads_release.zip`). Définir `GODOT_BIN` si Godot n'est pas dans le `PATH`. Le preset d'export `Web` vit dans `../rubik's-cubation/export_presets.cfg` (`variant/thread_support=false`, `rendering_method.web="gl_compatibility"`, `html/head_include`).

## Build et déploiement

Le projet n'est pas publié sur jsDelivr : `index.wasm` pèse environ 32 Mo et
dépasse la limite de 20 Mo par fichier de jsDelivr. Le déploiement se fait par
upload direct du contenu de `dist/` sur un hébergement statique
(`staging-koumoul.com` pour le staging).

Toutes les instructions pour l'admin qui uploade sur `staging-koumoul.com` sont
dans [`DEPLOYMENT.md`](DEPLOYMENT.md). En résumé :

```bash
npm ci
APP_BASE_URL="https://staging-koumoul.com/apps/data-fair-cube/main/" npm run build
# uploader tout le contenu de dist/ à la racine de cette URL
```

`APP_BASE_URL` est obligatoire : `build.sh` copie `src/` vers `dist/` et
remplace `http://localhost:3000/` par l'URL publique fournie dans
`dist/index.html`.

Ensuite, dans data-fair, créer une application pointant vers l'URL de `dist/`.
data-fair lit `config-schema.json` et les métadonnées de `index.html` pour créer
le formulaire et le catalogue. Le détail des champs de configuration et des
vérifications à faire est dans `DEPLOYMENT.md`.
