#!/bin/sh
# Déploie dans IRIS TOUT ce que le dépôt décrit, à chaque (re)création du container. Lancé par jupyter/start.sh (--after),
# DANS le container (monté sur /scripts), une fois IRIS démarré, le CPF merge appliqué et les venv Python prêts.
# Idempotent : chaque étape ne s'exécute que si son résultat est absent (démarrage normal = quelques secondes).
#   BOOTSTRAP_FORCE=1 : rejoue toutes les étapes (recharge + recompile tout)
#
# Déjà fait par le CPF merge (iris-merge.cpf) : bases, namespace TODO, ressources, applications, audit (événements système + utilisateur).
# Fait ici, dans l'ordre :
#   1. classes ObjectScript : modèles Meteo (tables, triggers CubeSync, cubes, tests), Air, Epi et Sante (qualité de l'air, épidémiologie, croisement), ZT, Todo.Prod, Todo.Kernel, PolyglotKernel
#   2. flux d'interopérabilité : composants pyprod (un fichier par pays, TodoMeteo, production TodoProduction) + liens de la production
#   3. pivots et tableaux de bord IRIS BI (src/Meteo/Analytics, src/Sante/Analytics)
#   4. DSW + MDX2JSON (téléchargés depuis GitHub) et leurs applications web
#   5. tâches planifiées : tests unitaires horaires, purge des messages d'interop (> 30 jours)
#   6. démarrage de la production + démarrage automatique
#   7. construction des cubes (seulement s'ils sont vides)
#   8. observabilité : métriques d'interopérabilité + métriques applicatives pour Prometheus (voir monitoring/)
#   9. tâche quotidienne de taille des globales
#  10. démonstration PHARMA (namespace PHARMA : classes, workflow, données synthétiques, cubes, flux pyprod) : scripts/bootstrap-pharma.sh
# Les DONNÉES (observations, référentiels) ne viennent pas du dépôt : voir notebooks/ et scripts/fetch_meteo.sh.
# Journal : /iris/bootstrap.log
set -u
export PYTHONDONTWRITEBYTECODE=1
FORCE="${BOOTSTRAP_FORCE:-0}"
PASSWORD="${JUPYTER_IRIS_PASSWORD:-SYS}"
PROD=TodoMeteo.MeteoProduction
VENV=/iris/venv

log() { printf '\n[%s] == %s\n' "$(date '+%F %T')" "$*"; }

# os <namespace> : exécute sur stdin du code ObjectScript dans ce namespace (OS authentication de irisowner)
os() { { cat; printf 'halt\n'; } | iris session IRIS -U "$1" 2>&1 | grep -a -v -E '^(Node: |[%A-Za-z]*> ?)?$'; }

# q <namespace> <expression> : valeur d'une expression ObjectScript
q() { printf 'write "R=",(%s),!\nhalt\n' "$2" | iris session IRIS -U "$1" 2>/dev/null | sed -n 's/.*R=//p' | tail -1; }

# qsql <namespace> <requête SQL> : première colonne de la première ligne (vide si erreur / aucune ligne)
qsql() { printf 'set rs=##class(%%SQL.Statement).%%ExecDirect(,"%s") if rs.%%Next() { write "R=",rs.%%GetData(1),! }\nhalt\n' "$2" | iris session IRIS -U "$1" 2>/dev/null | sed -n 's/.*R=//p' | tail -1; }

# need <namespace> <expression> : réussit si l'étape doit être faite (FORCE, ou l'expression ne vaut pas 1)
need() { [ "$FORCE" = 1 ] || [ "$(q "$1" "$2")" != 1 ]; }

classexists() { printf '##class(%%Dictionary.ClassDefinition).%%ExistsId("%s")' "$1"; }

# --- attente : namespace TODO utilisable
i=0; until [ "$(q TODO 1)" = 1 ]; do i=$((i+1)); [ $i -gt 60 ] && { echo "IRIS / namespace TODO indisponible"; exit 1; }; sleep 5; done

# --- 1. classes ObjectScript
for g in "Meteo:Meteo.Observation" "Air:Air.DailyMeasure" "Epi:Epi.WeeklyActivity" "Sante:Sante.AirEpiWeek" "ZT:ZT.Cty" "Todo/Prod:Todo.Prod.Connections" "Todo/Kernel:Todo.Kernel.Exec" "PolyglotKernel:PolyglotKernel.CodeExecutor"; do
  dir="${g%%:*}"; cls="${g##*:}"
  if need TODO "$(classexists "$cls")"; then
    log "1. classes : /src/$dir"
    os TODO <<OS
set sc=\$system.OBJ.Import("/src/$dir","ck/recursive") write "$dir : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
OS
  fi
done

# --- 2. flux d'interopérabilité (pyprod)
if need TODO "$(classexists "$PROD")"; then
  log "2. composants pyprod"
  [ -x "$VENV/bin/intersystems_pyprod" ] || PYTHONPATH= "$VENV/bin/pip" install -q intersystems_pyprod
  COUNTRY_FILES="$(cd /pyprod && python3 -B countries.py files)"
  COUNTRY_PACKAGES="$(cd /pyprod && python3 -B countries.py packages)"
  for SCRIPT in $COUNTRY_FILES TodoMeteo.py TodoSante.py TodoProduction.py; do
    echo "-- $SCRIPT"
    ( cd /pyprod && \
      IRISINSTALLDIR=/usr/irissys COMLIB=/usr/irissys/bin IRISUSERNAME=_SYSTEM IRISPASSWORD="$PASSWORD" IRISNAMESPACE=TODO \
      PYTHONPATH=/usr/irissys/lib/python:/iris/python LD_LIBRARY_PATH=/usr/irissys/bin \
      "$VENV/bin/intersystems_pyprod" "/pyprod/$SCRIPT" 2>&1 | grep -a -E 'rror|WARNING|finished' )
  done
  # liens BS -> BP -> BO de la page « Production Configuration » (voir src/Todo/Prod/Connections.cls)
  os TODO <<OS
set n=##class(Todo.Prod.Connections).InstallInPackage("TodoMeteo")+##class(Todo.Prod.Connections).InstallInPackage("TodoSante")
set l=\$listfromstring("$COUNTRY_PACKAGES"," ")
for i=1:1:\$listlength(l) { set n=n+##class(Todo.Prod.Connections).InstallInPackage(\$list(l,i)) }
write "Liens de la production : ",n," classes mises à jour",!
OS
fi

# --- 3. pivots et tableaux de bord
dash="$(qsql TODO "SELECT COUNT(*) FROM %DeepSee_Dashboard.Definition WHERE fullName LIKE 'Meteo/%'")"
if [ "$FORCE" = 1 ] || [ "${dash:-0}" -lt 1 ]; then
  log "3. pivots et tableaux de bord"
  os TODO <<'OS'
set sc=$system.OBJ.Import("/src/Meteo/Analytics","ck") write "Tableaux de bord : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
fi
dash="$(qsql TODO "SELECT COUNT(*) FROM %DeepSee_Dashboard.Definition WHERE fullName LIKE 'Sante/%'")"
if [ "$FORCE" = 1 ] || [ "${dash:-0}" -lt 1 ]; then
  log "3b. pivots et tableaux de bord Sante (air, épidémiologie)"
  os TODO <<'OS'
set sc=$system.OBJ.Import("/src/Sante/Analytics","ck") write "Tableaux de bord Sante : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
fi

# --- 4. DSW + MDX2JSON
if need TODO "\$select(##class(%Dictionary.ClassDefinition).%ExistsId(\"MDX2JSON.REST\")&&##class(%File).Exists(\"/iris/dsw/index.html\"):1,1:0)"; then
  log "4. DSW + MDX2JSON"
  if python3 -B /scripts/dsw-fetch.py /iris/dsw /tmp/mdx2json_src; then
    os TODO < /scripts/dsw-configure.os
  else
    echo "!! téléchargement de DSW impossible (réseau ?) : relancer le container, ou scripts/install-dsw.sh depuis l'hôte"
  fi
fi

# --- 5. tâches planifiées
log "5. tâches planifiées"
sh /scripts/create-purge-task.sh
if [ "$FORCE" = 1 ] || [ "$(qsql TODO "SELECT COUNT(*) FROM %SYS.Task WHERE TaskClass='Meteo.Test.Task'")" = 0 ]; then
  os TODO <<'OS'
set sc=##class(Meteo.Test.Task).Install(60)
write "Tests unitaires (toutes les 60 min) : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
fi

# --- 6. production : démarrage automatique + démarrage maintenant
log "6. production $PROD"
os TODO <<OS
if '##class(%Dictionary.ClassDefinition).%ExistsId("$PROD") { write "production absente",! quit }
set sc=##class(Ens.Director).SetAutoStart("$PROD")
write "démarrage automatique : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
do ##class(Ens.Director).GetProductionStatus(.rp,.rs)
if \$get(rs)'=1 { set sc=##class(Ens.Director).StartProduction("$PROD") write "démarrage : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),! }
OS

# --- 7. cubes (reconstruits seulement s'ils sont vides : les triggers Meteo.CubeSync les tiennent à jour ensuite)
log "7. cubes"
for cube in MeteoObservation MeteoTemperature SanteAirEpi; do
  fc="$(q TODO "##class(%DeepSee.Utils).%GetCubeFactClass(\"$cube\")")"
  n=0
  [ -n "$fc" ] && n="$(qsql TODO "SELECT COUNT(*) FROM $(echo "${fc%.*}" | tr . _).${fc##*.}")"
  if [ "$FORCE" = 1 ] || [ "${n:-0}" = 0 ]; then
    echo "-- construction du cube $cube"
    os TODO <<OS
set sc=##class(%DeepSee.Utils).%BuildCube("$cube",1,1) write "$cube : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
OS
  fi
done
# --- 8. métriques Prometheus : interopérabilité (iris_interop_*) + applicatives (todo_*), tâche de rafraîchissement, classe SAM dans %SYS
log "8. métriques Prometheus"
if need TODO "$(classexists Meteo.Metrics)"; then
  os TODO <<'OS'
set sc=$system.OBJ.Load("/src/Meteo/Metrics.cls","ck") write "Meteo.Metrics : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Meteo/MetricsTask.cls","ck") write "Meteo.MetricsTask : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
fi
os TODO <<OS
set sc=##class(Meteo.Metrics).Install(\$select("$FORCE"=1:1,1:0))
write "Métriques d'interopérabilité + applicatives : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
OS
# --- 9. tâche quotidienne (12h) : taille exacte des globales de TODO_DATA -> Admin.GlobalSize (lue par notebooks/todo-globales-classes.ipynb)
log "9. tâche taille des globales"
os TODO <<'OS'
set sc=$system.OBJ.Load("/src/Admin/GlobalSize.cls","ck") write "Admin.GlobalSize : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Admin/Cube/GlobalSize.cls","ck") write "Admin.Cube.GlobalSize : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Load("/src/Admin/GlobalSizeTask.cls","ck") write "Admin.GlobalSizeTask : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=##class(Admin.GlobalSizeTask).Install(12) write "Tâche quotidienne 12h : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
if '##class(%DeepSee.Utils).%CubeExists("AdminGlobalSize")||'##class(%DeepSee.Utils).%GetCubeFactClass("AdminGlobalSize") { set sc=##class(%DeepSee.Utils).%BuildCube("AdminGlobalSize",1,0) write "Cube AdminGlobalSize : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
# --- 10. démonstration PHARMA (distributeur pharmaceutique) : namespace PHARMA, voir scripts/bootstrap-pharma.sh (PHARMA_SIM=0 : sans commandes simulées)
sh /scripts/bootstrap-pharma.sh
log "terminé"
