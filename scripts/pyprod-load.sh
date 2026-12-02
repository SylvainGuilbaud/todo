#!/bin/sh
# Charge dans IRIS (namespace TODO) les composants de production écrits avec intersystems_pyprod.
# Usage : scripts/pyprod-load.sh [fichier.py]     (défaut : pyprod/TodoMeteo.py)
# Le script tourne dans le container (Embedded Python "python-first", service %Service_CallIn activé).
set -eu
SCRIPT="${1:-TodoMeteo.py}"
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris \
  /iris/venv/bin/intersystems_pyprod "/pyprod/$SCRIPT"

# Liens BS -> BP -> BO dans la page « Production Configuration » : les classes générées par pyprod ne redéfinissent pas
# OnGetConnections ; on l'ajoute à chaque hôte (voir src/Todo/Prod/Connections.cls, à charger avec scripts/load-classes.sh).
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
write "Liens de la production : ",##class(Todo.Prod.Connections).InstallInPackage("TodoMeteo")," classes mises à jour",!
halt
IRIS
