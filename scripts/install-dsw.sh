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

echo "== Classes MDX2JSON, applications web, extensions (addons) de DSW"
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.Load("/tmp/mdx2json_src/MDX2JSON/MDX2JSON.inc","ck") write "include : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.LoadDir("/tmp/mdx2json_src","ck",,1) write "MDX2JSON : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
zn "%SYS"
kill p set p("NameSpace")="TODO",p("Path")="/iris/dsw/",p("ServeFiles")=1,p("Recurse")=1,p("AutheEnabled")=64,p("CookiePath")="/dsw",p("Enabled")=1,p("Description")="DeepSeeWeb (interface des tableaux de bord)"
if ##class(Security.Applications).Exists("/dsw") { set sc=##class(Security.Applications).Modify("/dsw",.p) } else { set sc=##class(Security.Applications).Create("/dsw",.p) }
write "/dsw : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
kill p set p("NameSpace")="TODO",p("DispatchClass")="MDX2JSON.REST",p("AutheEnabled")=32,p("CookiePath")="/MDX2JSON/",p("Enabled")=1,p("Description")="API REST MDX2JSON (DSW)"
if ##class(Security.Applications).Exists("/MDX2JSON") { set sc=##class(Security.Applications).Modify("/MDX2JSON",.p) } else { set sc=##class(Security.Applications).Create("/MDX2JSON",.p) }
write "/MDX2JSON : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
zn "TODO"
set list=##class(%ListOfDataTypes).%New()
set rs=##class(%File).FileSetFunc("/iris/dsw/addons/","*.js") while rs.%Next() { do list.Insert("/dsw/addons/"_rs.ItemName) }
set sc=##class(MDX2JSON.Utils).CreateAddons(list) write "addons (",list.Count(),") : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
echo "DSW : http://localhost:8480/dsw/index.html"
