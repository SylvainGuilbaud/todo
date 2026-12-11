#!/bin/sh
# Charge dans IRIS (namespace TODO) les composants de production écrits avec intersystems_pyprod.
# Usage : scripts/pyprod-load.sh [fichier.py ...]     (défaut : un fichier par pays de pyprod/countries.py, puis TodoMeteo.py, TodoSante.py et TodoProduction.py :
#         la production, définie à part dans TodoProduction.py, référence les classes des autres fichiers)
# Le script tourne dans le container (Embedded Python "python-first", service %Service_CallIn activé).
set -eu
COUNTRY_FILES="$(cd "$(dirname "$0")/.." && python3 pyprod/countries.py files)"
COUNTRY_PACKAGES="$(cd "$(dirname "$0")/.." && python3 pyprod/countries.py packages)"
[ $# -eq 0 ] && set -- $COUNTRY_FILES TodoMeteo.py TodoSante.py TodoProduction.py
for SCRIPT in "$@"; do
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris \
  /iris/venv/bin/intersystems_pyprod "/pyprod/$SCRIPT"
done

# Liens BS -> BP -> BO dans la page « Production Configuration » : les classes générées par pyprod ne redéfinissent pas
# OnGetConnections ; on l'ajoute à chaque hôte (voir src/Todo/Prod/Connections.cls, à charger avec scripts/load-classes.sh).
docker exec -i todo-iris iris session IRIS -U TODO <<IRIS
set n=##class(Todo.Prod.Connections).InstallInPackage("TodoMeteo")+##class(Todo.Prod.Connections).InstallInPackage("TodoSante")
set l=\$listfromstring("$COUNTRY_PACKAGES"," ")
for i=1:1:\$listlength(l) { set n=n+##class(Todo.Prod.Connections).InstallInPackage(\$list(l,i)) }
write "Liens de la production : ",n," classes mises à jour",!
halt
IRIS
