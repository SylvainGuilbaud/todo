#!/bin/sh
# Lance à la demande les tests unitaires du data model Meteo (structure + validité des données, dont l'air et la santé : suite « sante ») dans le container.
# Usage : scripts/run-tests.sh [structure|data|sante|scenario|all]     (par défaut : all) ; code de sortie 1 si au moins un test échoue.
# Les mêmes tests tournent toutes les heures (tâche planifiée « Meteo - tests unitaires du data model », voir scripts/install-tests.sh).
set -eu
SUITE="${1:-all}"
case "$SUITE" in structure|data|sante|scenario|all) ;; *) echo "usage : $0 [structure|data|sante|scenario|all]" >&2; exit 2 ;; esac
OUT="$(docker exec -i todo-iris iris session IRIS -U TODO <<IRIS
set res=##class(Meteo.Test.Runner).Run("$SUITE")
write "RESULT-BEGIN",!
do ##class(Meteo.Test.Runner).Print(res)
write "RESULT-OK:",res.ok,!
halt
IRIS
)"
printf '%s\n' "$OUT" | sed -n '/RESULT-BEGIN/,$p' | grep -v -E 'RESULT-(BEGIN|OK)' | grep -v '^$' | grep -v '^TODO>' | iconv -f latin1 -t utf-8 || true
printf '%s\n' "$OUT" | grep -q 'RESULT-OK:1' || exit 1
