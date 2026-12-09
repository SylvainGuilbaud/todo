#!/usr/bin/env bash
# Exécute notebooks/todo-stress-test.ipynb sur le serveur EC2 de formation (instance iris-dev, namespace USER) :
#   1. copie la classe Todo.Stress.Load, le notebook et l'exécuteur sur le serveur, puis dans le container
#   2. installe matplotlib dans /tmp (pip --target, rien n'est modifié dans l'image)
#   3. compile la classe dans USER, exécute les cellules avec irispython, rapatrie les résultats
#   4. NETTOIE : supprime la classe, la globale ^TodoStress et /tmp/stress (même en cas d'échec)
# Résultat : notebooks/todo-stress-test-ec2.ipynb (copie du notebook avec sorties et graphiques).
#
# Usage : scripts/stress-ec2.sh
# Variables : EC2_REPO (défaut ../intersystems-iris-health-training : fournit cloudenv, clé SSH, hôte)
#             EC2_CONTAINER (défaut iris-health-training-dev), IRIS_NS (défaut USER), IRIS_INSTANCE (défaut iris)
set -euo pipefail
cd "$(dirname "$0")/.."
EC2_REPO="${EC2_REPO:-$PWD/../intersystems-iris-health-training}"
CONTAINER="${EC2_CONTAINER:-iris-health-training-dev}"
NS="${IRIS_NS:-USER}"
INSTANCE="${IRIS_INSTANCE:-iris}"
REMOTE_DIR=/tmp/stress

cd "$EC2_REPO" && source ./cloudenv && cd - >/dev/null
KEY="$EC2_REPO/${ACCESS_KEY_FILENAME#./}"
SSH_OPTS=(-i "$KEY" -o BatchMode=yes -o ConnectTimeout=15)
remote() { ssh "${SSH_OPTS[@]}" "$CLOUD_USERNAME@$PUBLIC_DNS" "$@"; }
log() { echo "[$(date '+%F %T')] $*"; }

cleanup() {
  log "Nettoyage sur le serveur"
  printf 'do $system.OBJ.DeletePackage("Todo.Stress")\nkill ^TodoStress\nhalt\n' \
    | remote "docker exec -i $CONTAINER iris session $INSTANCE -U $NS" >/dev/null 2>&1 || true
  remote "docker exec $CONTAINER rm -rf $REMOTE_DIR; rm -rf $REMOTE_DIR" || true
}
trap cleanup EXIT

log "Serveur : $(remote 'echo $(hostname) $(nproc) cœurs, load $(cut -d" " -f1-3 /proc/loadavg)')"
remote "mkdir -p $REMOTE_DIR"
scp "${SSH_OPTS[@]}" -q src/Todo/Stress/Load.cls notebooks/todo-stress-test.ipynb scripts/stress_run_notebook.py \
    "$CLOUD_USERNAME@$PUBLIC_DNS:$REMOTE_DIR/"
remote "docker cp $REMOTE_DIR $CONTAINER:$REMOTE_DIR && docker exec -u root $CONTAINER chown -R irisowner:irisowner $REMOTE_DIR"

log "Installation de matplotlib dans $REMOTE_DIR/pylib (container $CONTAINER)"
remote "docker exec $CONTAINER pip3 install -q --break-system-packages --target $REMOTE_DIR/pylib matplotlib 2>&1 | tail -2"

log "Compilation de Todo.Stress.Load dans $NS"
remote "docker exec -i $CONTAINER iris session $INSTANCE -U $NS" <<IRIS | grep -aE "Compilation|ERROR|Load finished" || true
do \$system.OBJ.Load("$REMOTE_DIR/Load.cls","ck")
halt
IRIS

log "Exécution du notebook (environ 4 minutes ; la charge CPU est visible sur le serveur)"
remote "docker exec -e PYTHONPATH=$REMOTE_DIR/pylib $CONTAINER bash -c 'cd $REMOTE_DIR && irispython $REMOTE_DIR/stress_run_notebook.py $REMOTE_DIR/todo-stress-test.ipynb $REMOTE_DIR/results.json $NS'"

log "Rapatriement des résultats"
remote "docker cp $CONTAINER:$REMOTE_DIR/results.json $REMOTE_DIR/results.json"
SERVER_INFO="$(remote 'echo "$(hostname), $(nproc) cœurs, $(lscpu | grep -m1 "Model name" | cut -d: -f2 | xargs)"')"
scp "${SSH_OPTS[@]}" -q "$CLOUD_USERNAME@$PUBLIC_DNS:$REMOTE_DIR/results.json" /tmp/stress-ec2-results.json

python3 -I - "$SERVER_INFO" "$PUBLIC_DNS" <<'PY'
import json, sys, datetime
info, host = sys.argv[1], sys.argv[2]
nb = json.load(open("notebooks/todo-stress-test.ipynb"))
res = json.load(open("/tmp/stress-ec2-results.json"))
for i, c in enumerate(nb["cells"]):
    if c["cell_type"] == "code":
        c["outputs"] = res["cells"].get(str(i), [])
        c["execution_count"] = None
nb["cells"].insert(1, {"cell_type": "markdown", "id": "ec2banner", "metadata": {}, "source": [
    f"> **Exécution sur le serveur EC2 de formation** (instance iris-dev, namespace USER) le {datetime.date.today():%d/%m/%Y} : {info}.\n",
    "> Résultats propres à ce serveur ; les cellules « Lecture du résultat » commentent les chiffres de l'exécution du 09/12/2026."]})
CONN = open("scripts/stress-ec2-connexion.md").read().replace("@@H@@", host)
nb["cells"].insert(2, {"cell_type": "markdown", "id": "ec2conn", "metadata": {}, "source": CONN.strip("\n").splitlines(True)})
import os   # conserve les commentaires « Lecture du résultat » déjà écrits pour les chiffres d'une exécution EC2
if os.path.exists("notebooks/todo-stress-test-ec2.ipynb"):
    old = json.load(open("notebooks/todo-stress-test-ec2.ipynb"))
    kept = [c for c in old["cells"] if c["cell_type"] == "markdown" and "serveur EC2 : 8 cœurs" in "".join(c["source"])]
    targets = [c for c in nb["cells"] if c["cell_type"] == "markdown" and "Lecture du résultat" in "".join(c["source"])]
    if len(kept) == len(targets):
        for t, k in zip(targets, kept): t["source"] = k["source"]
        print("commentaires EC2 conservés (chiffres de l'exécution du 09/12/2026 : à relire si le serveur ou la charge a changé)")
for c in nb["cells"]:   # la limite « Docker sur Mac » ne vaut pas pour un serveur Linux réel
    if c["cell_type"] == "markdown":
        c["source"] = [l for l in c["source"] if "Limite de ce banc d'essai" not in l]
json.dump(nb, open("notebooks/todo-stress-test-ec2.ipynb", "w"), ensure_ascii=False, indent=1)
print("erreur :", res["error"] or "aucune")
PY
rm -f /tmp/stress-ec2-results.json
log "OK : notebooks/todo-stress-test-ec2.ipynb"
