#!/bin/sh
# Charge (et compile) dans IRIS les classes ObjectScript du dépôt : modèle de données Meteo et noyau Todo.Kernel.Exec.
# Les autres dossiers de src/ (TodoMeteo, PolyglotKernel…) sont des exports du serveur, régénérés par pyprod / les extensions.
# Usage : scripts/load-classes.sh
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.LoadDir("/src/Meteo","ck",,1) write "Meteo : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.LoadDir("/src/Todo/Prod","ck",,1) write "Todo.Prod : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.LoadDir("/src/Todo/Kernel","ck",,1) write "Todo.Kernel : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
