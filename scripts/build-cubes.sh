#!/bin/sh
# Construit (ou reconstruit) les cubes Analytics du namespace TODO : MeteoObservation, MeteoTemperature, leurs jumeaux sur tables colonne MeteoObservationCol / MeteoTemperatureCol, et SanteAirEpi (croisement air x santé).
# Usage : scripts/build-cubes.sh [cube ...]        (sans argument : tous les cubes ; les cubes *Col sont tenus à jour par les triggers de Meteo.*Col, après chargement massif par scripts/load-columnar.sh il faut les reconstruire)
# Les cubes sont tenus à jour en temps réel par des triggers (Meteo.CubeSync) : inutile de les reconstruire après un flux.
#   La reconstruction sert après un chargement massif (INSERT %NOTRIGGER, notebook todo-load-meteo).
# SanteAirEpi (Sante.AirEpiWeek) est synchronisé par la production (Sante.Cross.RefreshWeeks, DSTIME) : ~3 min à reconstruire.
# La construction complète d'un cube relit toute la table de faits : plusieurs minutes pour MeteoObservation (6,4 M de lignes).
set -eu
CUBES="${*:-MeteoObservation MeteoTemperature MeteoObservationCol MeteoTemperatureCol SanteAirEpi AdminGlobalSize}"
for cube in $CUBES; do
  docker exec -i todo-iris iris session IRIS -U TODO <<IRIS
set sc=##class(%DeepSee.Utils).%BuildCube("$cube",1,1) write "$cube : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
halt
IRIS
done
