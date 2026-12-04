#!/bin/sh
# Installe DSW (DeepSeeWeb, interface web des tableaux de bord IRIS BI) et son API MDX2JSON dans le namespace TODO.
#   - DSW       : https://github.com/intersystems-community/DeepSeeWeb  (MIT, dossier dist/)  -> /iris/dsw (volume)
#   - MDX2JSON  : https://github.com/intersystems-community/Cache-MDX2JSON (MIT)               -> classes dans TODO
# Applications web : /dsw (fichiers statiques) et /MDX2JSON (API REST, authentification par mot de passe).
# Usage : scripts/install-dsw.sh      (idempotent) ; DSW : http://localhost:8480/dsw/index.html
set -eu
WORK="$(mktemp -d)"            # téléchargements dans un dossier neuf, hors du dépôt
trap 'rm -rf "$WORK"' EXIT

echo "== Téléchargement de DSW et de MDX2JSON"
git clone -q --depth 1 --filter=blob:none --sparse https://github.com/intersystems-community/DeepSeeWeb.git "$WORK/DeepSeeWeb"
git -C "$WORK/DeepSeeWeb" sparse-checkout set dist
git clone -q --depth 1 https://github.com/intersystems-community/Cache-MDX2JSON.git "$WORK/MDX2JSON"

echo "== Copie dans le container"
docker exec -u root todo-iris sh -c 'rm -rf /iris/dsw /tmp/mdx2json_src && mkdir -p /iris/dsw /tmp/mdx2json_src'
docker cp "$WORK/DeepSeeWeb/dist/." todo-iris:/iris/dsw
# le dossier MDX2JSON/ doit rester un sous-dossier : le nom du fichier .inc (MDX2JSON.MDX2JSON) en dépend
docker cp "$WORK/MDX2JSON/MDX2JSON" todo-iris:/tmp/mdx2json_src/MDX2JSON
# correctif de l'addon « carte du monde » (pivot à une colonne, légende avec valeurs négatives) : voir scripts/patch-dsw-worldmap.py
python3 "$(dirname "$0")/patch-dsw-worldmap.py" "$WORK/DeepSeeWeb/dist/addons/worldMap.js"
docker cp "$WORK/DeepSeeWeb/dist/addons/worldMap.js" todo-iris:/iris/dsw/addons/worldMap.js
docker exec -u root todo-iris sh -c 'chown -R irisowner:irisowner /iris/dsw /tmp/mdx2json_src'

echo "== Classes MDX2JSON, applications web, extensions (addons) de DSW (scripts/dsw-configure.os)"
docker exec -i todo-iris iris session IRIS -U TODO < "$(dirname "$0")/dsw-configure.os"
echo "DSW : http://localhost:8480/dsw/index.html"
