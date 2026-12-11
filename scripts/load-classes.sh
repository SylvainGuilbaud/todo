#!/bin/sh
# Charge (et compile) dans IRIS les classes ObjectScript du dépôt : modèles de données Meteo, Air, Epi et Sante (croisement air × santé) et noyau Todo.Kernel.Exec.
# Les autres dossiers de src/ (TodoMeteo, PolyglotKernel…) sont des exports du serveur, régénérés par pyprod / les extensions.
# Usage : scripts/load-classes.sh
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<'IRIS'
set sc=$system.OBJ.Import("/src/Meteo","ck/recursive") write "Meteo : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Air","ck/recursive") write "Air : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Epi","ck/recursive") write "Epi : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Sante","ck/recursive") write "Sante : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Todo/Prod","ck/recursive") write "Todo.Prod : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Todo/Kernel","ck/recursive") write "Todo.Kernel : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
halt
IRIS
