#!/usr/bin/env bash
# Sauvegarde externe quotidienne d'IRIS (exécutée sur l'HÔTE, pas dans le container).
# Principe (doc InterSystems "External Backup", GCDI_backup) :
#   1. Backup.General.ExternalFreeze()  -> bascule du journal, vidage des caches, écritures suspendues
#      (les lectures et les écritures en mémoire/journal continuent à être servies)
#   2. copie du volume Docker iris-data (bases, journaux, WIJ, configuration) par un container jetable
#   3. Backup.General.ExternalThaw()    -> reprise des écritures (garantie même en cas d'échec : trap)
# Le gel dure le temps de la copie ; la sauvegarde est cohérente et restaurable avec les journaux.
#
# Usage : scripts/backup-iris.sh            (sauvegarde + rotation)
# Variables : BACKUP_DIR (défaut ./backups), BACKUP_KEEP_DAYS (défaut 14), IRIS_CONTAINER (défaut todo-iris),
#             IRIS_INSTANCE (défaut IRIS)
# Planification quotidienne : voir README (cron / launchd), par ex. `0 2 * * * /chemin/todo/scripts/backup-iris.sh`.
set -euo pipefail

cd "$(dirname "$0")/.."
CONTAINER="${IRIS_CONTAINER:-todo-iris}"
INSTANCE="${IRIS_INSTANCE:-IRIS}"
BACKUP_DIR="${BACKUP_DIR:-$PWD/backups}"
KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"
STAMP="$(date +%Y%m%d-%H%M%S)"
ARCHIVE="iris-data-$STAMP.tar.gz"

log() { echo "[$(date '+%F %T')] $*"; }

docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true \
  || { log "ERREUR : le container $CONTAINER ne tourne pas"; exit 1; }

# Nom réel du volume monté sur /iris (dépend du nom du projet compose)
VOLUME="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/iris"}}{{.Name}}{{end}}{{end}}' "$CONTAINER")"
[ -n "$VOLUME" ] || { log "ERREUR : volume monté sur /iris introuvable"; exit 1; }
IMAGE="$(docker inspect -f '{{.Config.Image}}' "$CONTAINER")"   # image déjà présente : pas de pull

mkdir -p "$BACKUP_DIR"

iris_exec() {  # exécute des commandes ObjectScript lues sur stdin dans %SYS
  docker exec -i "$CONTAINER" iris session "$INSTANCE" -U %SYS
}

FROZEN=0
thaw() {
  [ "$FROZEN" = 1 ] || return 0
  log "Dégel des écritures (ExternalThaw)"
  if echo 'Set sc=##class(Backup.General).ExternalThaw() Write "THAW_RESULT=",$Select($System.Status.IsOK(sc):"OK",1:"KO"),! Halt' \
       | iris_exec | grep -q 'THAW_RESULT=OK'; then
    FROZEN=0
  else
    log "ERREUR CRITIQUE : ExternalThaw a échoué — exécuter manuellement : ##class(Backup.General).ExternalThaw()"
  fi
}
trap thaw EXIT INT TERM

log "Gel des écritures (ExternalFreeze) sur $CONTAINER"
if ! echo 'Set sc=##class(Backup.General).ExternalFreeze() Write "FREEZE_RESULT=",$Select($System.Status.IsOK(sc):"OK",1:"KO"),! Halt' \
     | iris_exec | grep -q 'FREEZE_RESULT=OK'; then
  log "ERREUR : ExternalFreeze a échoué"; exit 1
fi
FROZEN=1

log "Copie du volume $VOLUME -> $BACKUP_DIR/$ARCHIVE"
docker run --rm --user root --entrypoint tar \
  -v "$VOLUME":/iris:ro -v "$BACKUP_DIR":/backup \
  "$IMAGE" czf "/backup/$ARCHIVE.part" -C /iris .
mv "$BACKUP_DIR/$ARCHIVE.part" "$BACKUP_DIR/$ARCHIVE"

thaw
trap - EXIT INT TERM

log "Vérification de l'archive"
tar tzf "$BACKUP_DIR/$ARCHIVE" >/dev/null
log "OK : $BACKUP_DIR/$ARCHIVE ($(du -h "$BACKUP_DIR/$ARCHIVE" | cut -f1))"

log "Rotation : suppression des sauvegardes de plus de $KEEP_DAYS jours"
find "$BACKUP_DIR" -name 'iris-data-*.tar.gz' -mtime +"$KEEP_DAYS" -print -delete
