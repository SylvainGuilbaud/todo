#!/bin/sh
# Déploie la démonstration PHARMA (distributeur pharmaceutique, namespace PHARMA) à chaque (re)création du container. Lancé par scripts/bootstrap-iris.sh
# (étape 10), DANS le container (monté sur /scripts). Idempotent : chaque étape ne s'exécute que si son résultat est absent.
#   BOOTSTRAP_FORCE=1 : recharge et recompile les classes et la production (les DONNÉES ne sont jamais régénérées : voir PHARMA_RESEED)
#   PHARMA_RESEED=1   : efface et régénère le jeu de données (24 mois d'historique, environ 45 s)
#   PHARMA_SIM=0      : ne démarre pas la production (pas de commandes simulées)
#
# Déjà fait par le CPF merge (iris-merge.cpf) : bases PHARMA_DATA / PHARMA_CODE, namespace PHARMA, application web /pharma/api.
# Fait ici, dans l'ordre :
#   1. classes ObjectScript : src/Pharma (modèle, cubes, API REST, processus BPL, installation) et Todo.Prod.Connections (liens de la production)
#   2. sécurité et workflow : rôle IRIS PharmaValideur, comptes valideurs, rôles de workflow (Pharma.Setup:Workflow), tâche de purge des messages à 180 jours (Pharma.Setup:PurgeTask)
#   3. données synthétiques et construction des cubes PharmaVentes et PharmaStocks (Pharma.Seed:Run), seulement si les tables sont vides
#   4. flux pyprod : hôtes (PharmaFlux.py) et production (PharmaProduction.py) + liens de la page « Production Configuration »
#   5. démarrage automatique de la production PharmaFlux.PharmaProduction (et démarrage maintenant)
set -u
export PYTHONDONTWRITEBYTECODE=1
FORCE="${BOOTSTRAP_FORCE:-0}"
PASSWORD="${JUPYTER_IRIS_PASSWORD:-SYS}"
PROD=PharmaFlux.PharmaProduction
VENV=/iris/venv

log() { printf '\n[%s] == PHARMA %s\n' "$(date '+%F %T')" "$*"; }
os() { { cat; printf 'halt\n'; } | iris session IRIS -U "$1" 2>&1 | grep -a -v -E '^(Node: |[%A-Za-z]*> ?)?$'; }
q() { printf 'write "R=",(%s),!\nhalt\n' "$2" | iris session IRIS -U "$1" 2>/dev/null | sed -n 's/.*R=//p' | tail -1; }
qsql() { printf 'set rs=##class(%%SQL.Statement).%%ExecDirect(,"%s") if rs.%%Next() { write "R=",rs.%%GetData(1),! }\nhalt\n' "$2" | iris session IRIS -U "$1" 2>/dev/null | sed -n 's/.*R=//p' | tail -1; }
need() { [ "$FORCE" = 1 ] || [ "$(q "$1" "$2")" != 1 ]; }
classexists() { printf '##class(%%Dictionary.ClassDefinition).%%ExistsId("%s")' "$1"; }

# --- attente : namespace PHARMA créé par le CPF merge
i=0; until [ "$(q PHARMA 1)" = 1 ]; do i=$((i+1)); [ $i -gt 60 ] && { echo "namespace PHARMA indisponible"; exit 1; }; sleep 5; done

# --- 1. classes
if need PHARMA "$(classexists Pharma.API.REST)&&$(classexists Pharma.BPL.ValidationDeuxNiveaux)&&$(classexists Todo.Prod.Connections)"; then
  log "1. classes"
  os PHARMA <<'OS'
set sc=$system.OBJ.Import("/src/Todo/Prod","ck/recursive") write "Todo.Prod : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=$system.OBJ.Import("/src/Pharma","ck/recursive") write "Pharma : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
// le processus BPL génère ses classes (Context, Thread) à sa compilation : sur une instance neuve l'import peut les laisser non compilées (CLASS DOES NOT EXIST : Context)
set sc=$system.OBJ.Compile("Pharma.BPL.*","ckf") write "Pharma.BPL : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
fi

# --- application web de l'API (le CPF merge la crée ; ce rattrapage couvre une instance dont le CPF est antérieur)
os PHARMA <<'OS'
set sc=##class(Pharma.Setup).Application()
OS

# --- DSW et pivots / tableaux de bord DeepSee : DSW (appli /dsw, MDX2JSON) vit dans le namespace TODO et exige que le package MDX2JSON soit mappé dans PHARMA
log "DSW : package MDX2JSON mappé dans PHARMA, pivots et tableaux de bord (src/Pharma/Analytics)"
os %SYS <<'OS'
kill p set p("Database")="TODO_CODE"
if '##class(Config.MapPackages).Exists("PHARMA","MDX2JSON") { set sc=##class(Config.MapPackages).Create("PHARMA","MDX2JSON",.p) write "mapping MDX2JSON -> PHARMA : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),! }
OS
os PHARMA <<'OS'
set sc=$system.OBJ.Import("/src/Pharma/Analytics","ck") write "Pivots et tableaux de bord Pharma : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS

# --- 2. sécurité et workflow
log "2. sécurité et workflow"
os PHARMA <<'OS'
set sc=##class(Pharma.Setup).Workflow() write "Pharma.Setup:Workflow : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
set sc=##class(Pharma.Setup).PurgeTask(180) write "Pharma.Setup:PurgeTask (rétention 180 j) : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS

# --- 3. données et cubes
n="$(qsql PHARMA "SELECT COUNT(*) FROM Pharma.Produit")"
if [ "${PHARMA_RESEED:-0}" = 1 ] || [ "${n:-0}" = 0 ]; then
  log "3. jeu de données synthétique (24 mois) et cubes"
  os PHARMA <<'OS'
set sc=##class(Pharma.Seed).Run(24) write "Pharma.Seed:Run : ",$select(sc:"OK",1:$system.Status.GetErrorText(sc)),!
OS
else
  for cube in PharmaVentes PharmaStocks; do
    fc="$(q PHARMA "##class(%DeepSee.Utils).%GetCubeFactClass(\"$cube\")")"
    c=0; [ -n "$fc" ] && c="$(qsql PHARMA "SELECT COUNT(*) FROM $(echo "${fc%.*}" | tr . _).${fc##*.}")"
    if [ "${c:-0}" = 0 ]; then
      log "3. construction du cube $cube"
      os PHARMA <<OS
set sc=##class(%DeepSee.Utils).%BuildCube("$cube",1,0) write "$cube : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
OS
    fi
  done
fi

# --- 4. flux pyprod
if need PHARMA "$(classexists $PROD)"; then
  log "4. composants pyprod"
  [ -x "$VENV/bin/intersystems_pyprod" ] || PYTHONPATH= "$VENV/bin/pip" install -q intersystems_pyprod
  for SCRIPT in PharmaFlux.py PharmaProduction.py; do
    echo "-- $SCRIPT"
    ( cd /pyprod && \
      IRISINSTALLDIR=/usr/irissys COMLIB=/usr/irissys/bin IRISUSERNAME=_SYSTEM IRISPASSWORD="$PASSWORD" IRISNAMESPACE=PHARMA \
      PYTHONPATH=/usr/irissys/lib/python:/iris/python LD_LIBRARY_PATH=/usr/irissys/bin \
      "$VENV/bin/intersystems_pyprod" "/pyprod/$SCRIPT" 2>&1 | grep -a -E 'rror|WARNING|finished' )
  done
  os PHARMA <<'OS'
write "Liens de la production : ",##class(Todo.Prod.Connections).InstallInPackage("PharmaFlux")," classes mises à jour",!
OS
fi

# --- 5. production : démarrage automatique + démarrage maintenant
if [ "${PHARMA_SIM:-1}" != 0 ]; then
  log "5. production $PROD"
  os PHARMA <<OS
if '##class(%Dictionary.ClassDefinition).%ExistsId("$PROD") { write "production absente",! quit }
set sc=##class(Ens.Director).SetAutoStart("$PROD")
write "démarrage automatique : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),!
do ##class(Ens.Director).GetProductionStatus(.rp,.rs)
if \$get(rs)'=1 { set sc=##class(Ens.Director).StartProduction("$PROD") write "démarrage : ",\$select(sc:"OK",1:\$system.Status.GetErrorText(sc)),! }
OS
fi
log "terminé"
