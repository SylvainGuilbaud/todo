#!/bin/sh
# Pilote la production TodoMeteo avec le module intersystems_pyprod.director, depuis le container.
# Usage : scripts/pyprod-director.sh start|stop|restart|status|clean|update
set -eu
ACTION="${1:-status}"
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" \
  -e IRISNAMESPACE=TODO -e PYTHONPATH=/usr/irissys/lib/python:/iris/python -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -e ACTION="$ACTION" -e PRODUCTION="${PRODUCTION:-TodoMeteo.MeteoProduction}" \
  todo-iris /iris/venv/bin/python -c '
import os
from intersystems_pyprod import director as d
a, p = os.environ["ACTION"], os.environ["PRODUCTION"]
if a == "start":     print("start :", d.start_production(p))
elif a == "stop":    print("stop  :", d.stop_production(timeout=20, force=True))
elif a == "restart": print("restart:", d.restart_production(timeout=20, force=True))
elif a == "update":  print("update:", d.update_production())
elif a == "clean":   print("clean :", d.clean_production())
status, name, state = d.get_production_status()
print("état  :", name or "-", {"1": "en cours", "2": "arrêtée", "3": "suspendue", "4": "en difficulté"}.get(str(state), state))
'
