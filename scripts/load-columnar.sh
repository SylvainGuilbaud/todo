#!/bin/sh
# Charge (ou recharge) les tables à stockage colonne Meteo.ObservationCol et Meteo.TemperatureCol depuis Meteo.Observation et Meteo.Temperature.
# Ensuite, les business operations de la production les tiennent à jour au fil de l'eau (pyprod/meteo_columnar.py).
# Usage : scripts/load-columnar.sh
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.Import("/src/Meteo/ObservationCol.cls","ck") write "ObservationCol : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Meteo/TemperatureCol.cls","ck") write "TemperatureCol : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
docker exec -t \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python -e PYTHONUNBUFFERED=1 \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris /iris/venv/bin/python -c "
import meteo_columnar
obs, temp = meteo_columnar.load_all()
print(f'Meteo.ObservationCol : {obs} lignes ; Meteo.TemperatureCol : {temp} lignes')"
