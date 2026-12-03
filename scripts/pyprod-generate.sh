#!/bin/sh
# Montre pas à pas comment intersystems_pyprod génère les classes IRIS (ObjectScript) à partir d'un fichier Python, et les charge dans IRIS.
#
# Usage : scripts/pyprod-generate.sh [fichier.py] [dossier-de-sortie]
#         fichier.py          fichier de pyprod/ à traiter (défaut : TodoIndia.py)
#         dossier-de-sortie   où copier les .cls générés, pour les lire (défaut : generated/<fichier>/ ; non versionné)
#
# Principe : un fichier pyprod est du Python ordinaire qui décrit des composants d'interopérabilité avec des classes dérivées de
# BusinessService, BusinessProcess, BusinessOperation, InboundAdapter, OutboundAdapter, JsonSerialize (messages) et Production.
# La commande « intersystems_pyprod » importe ce fichier, lit ses classes et génère une classe IRIS par classe Python :
# ces classes ObjectScript appellent le code Python (Embedded Python) quand le moteur d'interopérabilité les exécute.
# C'est ce que fait aussi scripts/pyprod-load.sh, sans les explications (et pour les trois fichiers de la production).
set -eu
FILE="${1:-TodoIndia.py}"
NAME="${FILE%.py}"
OUT="${2:-generated/$NAME}"
CONTAINER=todo-iris
REMOTE_OUT="/tmp/pyprod-classes-$NAME"

title() { printf '\n\033[1m== %s\033[0m\n' "$1"; }

title "1. Le source Python : ce que pyprod va lire (pyprod/$FILE)"
echo "Package IRIS cible :"
grep -E '^iris_package_name' "pyprod/$FILE" | sed 's/^/   /'
echo "Classes Python (une classe IRIS sera générée pour chacune) :"
grep -E '^class [A-Za-z0-9_]+\(' "pyprod/$FILE" | sed -E 's/^class ([A-Za-z0-9_]+)\((.*)\):.*/   \1  <-  \2/'

title "2. L'environnement exigé par la commande (Embedded Python « python-first »)"
cat <<'ENVDOC'
   IRISINSTALLDIR, COMLIB, LD_LIBRARY_PATH  : où trouver l'installation IRIS et ses bibliothèques
   PYTHONPATH                               : doit contenir le module « iris » (/usr/irissys/lib/python) et intersystems_pyprod
   IRISUSERNAME / IRISPASSWORD / IRISNAMESPACE : compte et namespace dans lesquels les classes sont créées (TODO)
   service %Service_CallIn activé           : voir iris-merge.cpf (sinon « import iris » ne peut pas se connecter)
ENVDOC

title "3. Génération et chargement :  intersystems_pyprod -o <dossier> /pyprod/$FILE"
docker exec "$CONTAINER" rm -rf "$REMOTE_OUT"
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod "$CONTAINER" \
  /iris/venv/bin/intersystems_pyprod -o "$REMOTE_OUT" "/pyprod/$FILE" 2>&1 | grep -a -E 'Loading|Compiling class|WARNING|rror|finished' | sed 's/^/   /'
# Options utiles de la commande : -o <dossier> (copie les .cls générés), -m <module.python> (au lieu d'un chemin de fichier),
# -s <racine> (racine des sources pour résoudre les noms de modules), --manual (mode manuel).

title "4. Les classes ObjectScript générées (copiées dans $OUT)"
rm -rf "$OUT"; mkdir -p "$OUT"
docker cp "$CONTAINER:$REMOTE_OUT/." "$OUT"
ls -1 "$OUT" | sed 's/^/   /'
FIRST="$(ls "$OUT"/*BS.cls 2>/dev/null | head -1 || true)"
[ -n "$FIRST" ] || FIRST="$(ls "$OUT"/*.cls | head -1)"
echo; echo "Extrait de $(basename "$FIRST") :"
sed -n '1,28p' "$FIRST" | sed 's/^/   | /'

title "5. Les classes sont maintenant dans IRIS (namespace TODO)"
PACKAGE="$(grep -E '^iris_package_name' "pyprod/$FILE" | sed -E 's/.*"(.*)".*/\1/')"
docker exec -i "$CONTAINER" iris session IRIS -U TODO <<IRIS | grep -a -E '^   ' || true
set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Super FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ? ORDER BY Name","$PACKAGE.")
while rs.%Next() { write "   ",rs.%Get("Name"),"   extends ",rs.%Get("Super"),! }
halt
IRIS

title "6. Liens BS -> BP -> BO dans « Production Configuration »"
echo "   Les classes générées ne redéfinissent pas OnGetConnections (et la régénération efface celle qu'on y avait ajoutée) : on la réinstalle"
echo "   avec src/Todo/Prod/Connections.cls (même étape que scripts/pyprod-load.sh)."
docker exec -i "$CONTAINER" iris session IRIS -U TODO <<IRIS | grep -a -E '^   ' || true
write "   classes mises à jour : ",##class(Todo.Prod.Connections).InstallInPackage("$PACKAGE"),!
halt
IRIS

title "Pour aller plus loin"
cat <<'NEXT'
   scripts/pyprod-load.sh           charge TOUTE la production (hôtes TodoIndia.py et TodoMeteo.py, puis la production TodoProduction.py)
   scripts/pyprod-director.sh update applique les changements à la production en cours d'exécution
NEXT
