#!/bin/sh
# Charge dans IRIS BI (namespace TODO) les pivots et tableaux de bord de src/Meteo/Analytics/ (dossier « Meteo »).
# Régénérer d'abord les fichiers si besoin : python3 scripts/gen_dashboards.py
# Usage : scripts/load-dashboards.sh
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.LoadDir("/src/Meteo/Analytics","ck",,0) write "Tableaux de bord : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
