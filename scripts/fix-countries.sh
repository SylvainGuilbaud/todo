#!/bin/sh
# Rattache au bon pays les données des flux pays / capitales (voir scripts/fix_countries.py). Idempotent.
set -eu
docker cp "$(dirname "$0")/fix_countries.py" todo-iris:/tmp/fix_countries.py
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris /iris/venv/bin/python /tmp/fix_countries.py
