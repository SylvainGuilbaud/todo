#!/bin/sh
# Installe la tâche planifiée horaire qui exécute les tests unitaires du data model (Meteo.Test.Task) dans le container.
# Idempotent : remplace la tâche si elle existe. Résultats : ^TodoMeteo.TestRun ; échec : avertissement dans messages.log.
# Usage : scripts/install-tests.sh [minutes entre deux exécutions, 60 par défaut]
set -eu
docker exec -i todo-iris iris session IRIS -U TODO <<IRIS
set sc=##class(Meteo.Test.Task).Install(${1:-60})
write "tâche planifiée : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
halt
IRIS
