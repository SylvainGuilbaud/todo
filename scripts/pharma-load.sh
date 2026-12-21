#!/bin/sh
# Charge dans IRIS (namespace PHARMA) les composants de production du distributeur pharmaceutique, écrits avec intersystems_pyprod :
# PharmaFlux.py (hôtes) puis PharmaProduction.py (la production référence leurs classes).
# Usage : scripts/pharma-load.sh [fichier.py ...]        Se lance depuis l'hôte ; dans le container, scripts/bootstrap-pharma.sh fait la même chose.
set -eu
[ $# -eq 0 ] && set -- PharmaFlux.py PharmaProduction.py
for SCRIPT in "$@"; do
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=PHARMA \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris \
  /iris/venv/bin/intersystems_pyprod "/pyprod/$SCRIPT"
done
# Liens BS -> BP -> BO de la page « Production Configuration » (classe Todo.Prod.Connections, chargée dans PHARMA par bootstrap-pharma.sh)
docker exec -i todo-iris iris session IRIS -U PHARMA <<'IRIS'
write "Liens de la production : ",##class(Todo.Prod.Connections).InstallInPackage("PharmaFlux")," classes mises à jour",!
halt
IRIS
