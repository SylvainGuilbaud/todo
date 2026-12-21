#!/bin/sh
# Charge dans IRIS BI (namespace TODO) les pivots et tableaux de bord de src/Meteo/Analytics/ (dossier « Meteo ») et src/Sante/Analytics/ (dossier « Sante » : air, épidémiologie).
# Régénérer d'abord les fichiers si besoin : python3 scripts/gen_dashboards.py ; python3 scripts/gen_dashboards.py --col (dossier « MeteoCol », cubes sur les tables à stockage colonne) ; python3 scripts/gen_sante_dashboards.py ; python3 scripts/gen_admin_dashboards.py (dossier « Admin »)
# Usage : scripts/load-dashboards.sh
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.Import("/src/Meteo/Analytics","ck") write "Tableaux de bord Meteo : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Meteo/AnalyticsCol","ck") write "Tableaux de bord MeteoCol (cubes sur tables colonne) : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Sante/Analytics","ck") write "Tableaux de bord Sante : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Admin/Analytics","ck") write "Tableaux de bord Admin (taille des globales) : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
zn "PHARMA"
set sc=$system.OBJ.Import("/src/Pharma/Analytics","ck") write "Tableaux de bord Pharma (namespace PHARMA, dossier Pharma) : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
