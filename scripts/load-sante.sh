#!/bin/sh
# Chargement massif (une seule fois) des données historiques qualité de l'air + épidémiologie, dans le container (module iris d'Embedded Python).
# Usage : scripts/load-sante.sh [epi] [atmo] [geodair] | all   [--from AAAA-MM-JJ] [--to AAAA-MM-JJ] [--workers N] [--force] [--archive-dir DOSSIER]
#   epi      Santé publique France (Odissé) : urgences / SOS Médecins par département et semaine (~1 min)
#   atmo     Atmo France : indice ATMO par département depuis le 2023-12-31 (~1 requête par jour)
#   geodair  Geod'air : concentrations des stations depuis le 2021-01-01 (~2 200 fichiers de 10 Mo : plusieurs dizaines de minutes)
# Reprenable : les jours déjà chargés sont sautés. Ensuite, la production TodoMeteo alimente les mêmes tables au fil de l'eau.
set -eu
docker exec -t \
  -e IRISINSTALLDIR=/usr/irissys -e COMLIB=/usr/irissys/bin \
  -e IRISUSERNAME=_SYSTEM -e IRISPASSWORD="${IRIS_PASSWORD:-SYS}" -e IRISNAMESPACE=TODO \
  -e PYTHONPATH=/usr/irissys/lib/python:/iris/python -e PYTHONUNBUFFERED=1 \
  -e LD_LIBRARY_PATH=/usr/irissys/bin \
  -w /pyprod todo-iris /iris/venv/bin/python /pyprod/sante_load.py "$@"
