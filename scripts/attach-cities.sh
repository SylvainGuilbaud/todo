#!/bin/sh
# Rattache à une ville les stations sans ville (voir scripts/attach_cities.py). Idempotent.
set -eu
docker cp "$(dirname "$0")/attach_cities.py" todo-iris:/tmp/attach_cities.py
docker exec \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris /iris/venv/bin/python /tmp/attach_cities.py
