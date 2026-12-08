#!/usr/bin/env bash
#
# test_env.sh : test de bout en bout de l'environnement de ce dépôt (stack docker-compose).
# Lecture seule par défaut. Vérifie, dans l'ordre :
#   1. check_env.sh (relevé de l'instance et de l'hôte, aucun point bloquant)
#   2. conteneurs de la stack en marche
#   3. accès réseau : superserver (41972), web gateway (8480), métriques Prometheus
#   4. contenu déployé dans IRIS : namespace TODO, classes Meteo, production, cubes
#   5. optionnel (FREEZE_TEST=1) : cycle iris freeze / iris thaw, celui de scripts/backup-iris.sh
#
# Usage : ./test_env.sh
#         FREEZE_TEST=1 ./test_env.sh        (suspend brièvement les écritures d'IRIS)
#         IRIS_CONTAINER=autre WEB_PORT=8480 ./test_env.sh
#
# Code de sortie : 0 = tout est bon, 1 = au moins un test en échec.

set -o pipefail
cd "$(dirname "$0")"

CONTAINER="${IRIS_CONTAINER:-todo-iris}"
INSTANCE="${IRIS_INSTANCE:-IRIS}"
NS="${IRIS_NAMESPACE:-TODO}"
WEB_PORT="${WEB_PORT:-8480}"
SS_PORT="${SS_PORT:-41972}"
STACK="${STACK_CONTAINERS:-todo-iris todo-webgateway todo-analytics-ui todo-map-ui todo-prometheus todo-grafana todo-alloy}"

PASS=0; FAIL=0; SKIP=0
ok()    { printf '  [ OK ] %s\n' "$*"; PASS=$((PASS + 1)); }
fail()  { printf '  [FAIL] %s\n' "$*"; FAIL=$((FAIL + 1)); }
skip()  { printf '  [SKIP] %s\n' "$*"; SKIP=$((SKIP + 1)); }
title() { printf '\n== %s ==\n' "$*"; }

command -v docker >/dev/null 2>&1 || { echo "docker introuvable"; exit 1; }

# Exécute des commandes ObjectScript dans le namespace $NS et renvoie la sortie entre marqueurs
iris_eval() {  # $1 = expression ObjectScript ; affiche sa valeur
  printf 'write "<<",(%s),">>",!\nhalt\n' "$1" \
    | docker exec -i "$CONTAINER" iris session "$INSTANCE" -U "$NS" 2>/dev/null \
    | tr -d '\r' | sed -n 's/.*<<\(.*\)>>.*/\1/p' | tail -1
}
expect() {  # $1 = libellé, $2 = valeur attendue, $3 = expression ObjectScript
  local v; v="$(iris_eval "$3")"
  if [[ "$v" == "$2" ]]; then ok "$1"; else fail "$1 (attendu '$2', obtenu '${v:-rien}')"; fi
}

### 1. check_env.sh ##############################################################
title "check_env.sh"
if out="$(./check_env.sh 2>&1)"; then
  ok "check_env.sh : $(grep -E '^Bilan hôte' <<<"$out" | head -1)"
else
  fail "check_env.sh signale des points bloquants :"; grep -E '\[FAIL\]' <<<"$out" | sed 's/^/        /'
fi

### 2. Conteneurs ################################################################
title "Conteneurs de la stack"
for c in $STACK; do
  st="$(docker inspect -f '{{.State.Status}}' "$c" 2>/dev/null)"
  if [[ "$st" == running ]]; then ok "$c"
  elif [[ -z "$st" ]]; then skip "$c absent (profil non démarré ?)"
  else fail "$c : $st"; fi
done

### 3. Réseau ####################################################################
title "Accès réseau"
if (exec 3<>"/dev/tcp/127.0.0.1/$SS_PORT") 2>/dev/null; then ok "superserver 127.0.0.1:$SS_PORT"; else fail "superserver 127.0.0.1:$SS_PORT injoignable"; fi
code="$(curl -s -o /dev/null -m 10 -w '%{http_code}' "http://localhost:$WEB_PORT/csp/sys/UtilHome.csp")"
[[ "$code" == 200 ]] && ok "portail de gestion via la web gateway (HTTP $code)" || fail "portail de gestion : HTTP $code"
metrics="$(curl -s -m 10 "http://localhost:$WEB_PORT/api/monitor/metrics")"
if grep -q '^iris_' <<<"$metrics"; then
  ok "métriques Prometheus ($(grep -c '^iris_' <<<"$metrics") séries iris_*)"
  grep -q '^iris_cpu_pct' <<<"$metrics" && ok "iris_cpu_pct exposée (CPU vu depuis IRIS)" || skip "iris_cpu_pct absente de cette version"
else
  fail "métriques Prometheus vides"
fi

### 4. Contenu déployé ##############################################################
title "Contenu déployé dans IRIS (namespace $NS)"
if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" == true ]]; then
  expect "namespace $NS"                           1 '##class(%SYS.Namespace).Exists("'"$NS"'")'
  expect "classe Meteo.Observation compilée"       1 '##class(%Dictionary.CompiledClass).%ExistsId("Meteo.Observation")'
  expect "cube MeteoObservation"                   1 '##class(%DeepSee.Utils).%CubeExists("MeteoObservation")'
  expect "production Todo en cours d'exécution"    1 '##class(Ens.Director).IsProductionRunning()'
  expect "base TODO_DATA montée"                   1 '$zu(49,"/iris/databases/todo_data/")["%DB_TODO_DATA"'
  expect "base TODO_CODE montée"                   1 '$zu(49,"/iris/databases/todo_code/")["%DB_TODO_CODE"'
else
  skip "conteneur $CONTAINER arrêté"
fi

### 5. Gel / dégel ###################################################################
title "Gel / dégel (iris freeze / thaw)"
if [[ -n "${FREEZE_TEST:-}" ]]; then
  if docker exec "$CONTAINER" iris freeze "$INSTANCE" timeout=60 >/dev/null 2>&1; then
    ok "iris freeze"
    if docker exec "$CONTAINER" iris thaw "$INSTANCE" >/dev/null 2>&1; then ok "iris thaw"
    else fail "iris thaw : exécuter manuellement  docker exec $CONTAINER iris thaw $INSTANCE"; fi
  else
    fail "iris freeze"
  fi
else
  skip "désactivé (FREEZE_TEST=1 pour tester le cycle de gel, il suspend brièvement les écritures)"
fi

echo
echo "Bilan : $PASS réussi(s), $FAIL en échec, $SKIP ignoré(s)."
exit $(( FAIL > 0 ? 1 : 0 ))
