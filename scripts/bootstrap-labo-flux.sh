#!/bin/sh
# Déploie les productions d'interopérabilité LABO (pyprod + workflow + API REST) DANS le container (monté sur /scripts). Idempotent.
# Prérequis : scripts/bootstrap-labo.sh (classes et données). Déjà fait par le CPF merge : namespaces (Interop=1), mappings ^Labo.Sim*, applications web /labo-*/api, rôles.
#   LABO_SIM=0 : ne démarre pas les productions (pas d'activité simulée)
#   Applications déployées pour l'instant : SIL (LABOSIL) et microbiologie (LABOMICRO). Les autres (anapath, genet, banque, hub, FHIR) suivront le même modèle.
set -u
export PYTHONDONTWRITEBYTECODE=1
PASSWORD="${JUPYTER_IRIS_PASSWORD:-SYS}"
VENV=/iris/venv
log() { printf '\n[%s] == LABO flux %s\n' "$(date '+%F %T')" "$*"; }
os() { { cat; printf 'halt\n'; } | iris session IRIS -U "$1" 2>&1 | grep -a -v -E '^(Node: |[%A-Za-z]*> ?)?$'; }

[ -x "$VENV/bin/intersystems_pyprod" ] || PYTHONPATH= "$VENV/bin/pip" install -q intersystems_pyprod

deploy() {   # $1 = namespace, $2 = package pyprod, $3 = hôtes.py, $4 = production.py, $5 = classe de production
  log "$1 : classes et composants pyprod"
  for SCRIPT in "$3" "$4"; do
    ( cd /pyprod && \
      IRISINSTALLDIR=/usr/irissys COMLIB=/usr/irissys/bin IRISUSERNAME=_SYSTEM IRISPASSWORD="$PASSWORD" IRISNAMESPACE="$1" \
      PYTHONPATH=/usr/irissys/lib/python:/iris/python LD_LIBRARY_PATH=/usr/irissys/bin \
      "$VENV/bin/intersystems_pyprod" "/pyprod/$SCRIPT" 2>&1 | grep -a -E 'rror|WARNING|finished' )
  done
  os "$1" <<OS
write "Liens de la production : ",##class(Todo.Prod.Connections).InstallInPackage("$2")," classes mises à jour",!
OS
  if [ "${LABO_SIM:-1}" != 0 ]; then
    os "$1" <<OS
set sc=##class(Ens.Director).SetAutoStart("$5") write "démarrage automatique : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
do ##class(Ens.Director).GetProductionStatus(.rp,.rs)
if \$get(rs)'=1 { set sc=##class(Ens.Director).StartProduction("$5") write "démarrage : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),! }
OS
  fi
}

# --- SIL
log "SIL : classes (service, API REST, installation) et workflow"
os LABOSIL <<'OS'
set sc=$system.OBJ.Import("/src/Todo/Prod","ck/recursive") write "Todo.Prod : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/LaboSil","ck/recursive") write "LaboSil : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=##class(LaboSil.Setup).Workflow() write "LaboSil.Setup:Workflow : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
deploy LABOSIL LaboSilFlux LaboSilFlux.py LaboSilProduction.py LaboSilFlux.LaboSilProduction
# --- Microbiologie
log "MICRO : classes (service, API REST, installation), application web et workflow"
os LABOMICRO <<'OS'
set sc=$system.OBJ.Load("/src/Labo/Micro/Service.cls","ck") write "Labo.Micro.Service : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Todo/Prod","ck/recursive") write "Todo.Prod : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/LaboMicro","ck/recursive") write "LaboMicro : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=##class(LaboMicro.Setup).Workflow() write "LaboMicro.Setup:Workflow : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
os %SYS <<'OS'
set n="/labo-micro/api" if ##class(Security.Applications).Exists(n) { write "application web ",n," : déjà présente",! } else { set p("NameSpace")="LABOMICRO",p("DispatchClass")="LaboMicro.API.REST",p("AutheEnabled")=32,p("Enabled")=1,p("CookiePath")="/labo-micro/",p("Description")="API REST de l'application microbiologie" set sc=##class(Security.Applications).Create(n,.p) write "application web ",n," : ",$select(sc:"créée",1:$system.Status.GetErrorText(sc)),! }
OS
deploy LABOMICRO LaboMicroFlux LaboMicroFlux.py LaboMicroProduction.py LaboMicroFlux.LaboMicroProduction
log "terminé"
