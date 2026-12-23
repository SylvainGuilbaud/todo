#!/bin/sh
# Charge dans IRIS les composants pyprod d'une production LABO (depuis l'hôte ; dans le container, scripts/bootstrap-labo-flux.sh fait la même chose).
# Usage : scripts/labo-load.sh sil          (production LaboSilFlux.LaboSilProduction dans LABOSIL)
#         scripts/labo-load.sh micro        (production LaboMicroFlux.LaboMicroProduction dans LABOMICRO)
set -eu
APP="${1:-sil}"
case "$APP" in
  sil) NS=LABOSIL; HOTES=LaboSilFlux.py; PROD=LaboSilProduction.py; PKG=LaboSilFlux ;;
  micro) NS=LABOMICRO; HOTES=LaboMicroFlux.py; PROD=LaboMicroProduction.py; PKG=LaboMicroFlux ;;
  *) echo "application inconnue : $APP"; exit 1 ;;
esac
for SCRIPT in $HOTES $PROD; do
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=$NS \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris \
  /iris/venv/bin/intersystems_pyprod "/pyprod/$SCRIPT"
done
docker exec -i todo-iris iris session IRIS -U $NS <<IRIS
write "Liens de la production : ",##class(Todo.Prod.Connections).InstallInPackage("$PKG")," classes mises à jour",!
halt
IRIS
