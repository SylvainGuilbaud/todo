#!/usr/bin/env bash
# Sauvegarde externe quotidienne d'IRIS (exécutée sur l'HÔTE, pas dans le container).
# Principe (doc InterSystems "External Backup", GCDI_backup) :
#   1. iris freeze <instance>           -> bascule du journal, vidage des caches, écritures suspendues
#      (les lectures et les écritures en mémoire/journal continuent à être servies)
#   2. copie brute (cp -a, sans compression) du volume Docker iris-data (bases, journaux, WIJ, configuration)
#      vers un volume temporaire, dans la VM Docker : c'est la seule phase pendant laquelle IRIS est gelé
#   3. iris thaw <instance>             -> reprise des écritures (garantie même en cas d'échec : trap)
#   4. après le dégel : compression multi-cœurs (zstd -T0) du snapshot vers BACKUP_DIR, puis suppression du volume temporaire
# La sauvegarde est cohérente et restaurable avec les journaux.
#
# Usage : scripts/backup-iris.sh            (sauvegarde + rotation)
# Variables : BACKUP_DIR (défaut ./backups), BACKUP_KEEP_DAYS (défaut 14), IRIS_CONTAINER (défaut todo-iris),
#             IRIS_INSTANCE (défaut IRIS),
#             FREEZE_TIMEOUT (défaut 1800 s)
# Planification quotidienne : voir README (cron / launchd), par ex. `0 2 * * * /chemin/todo/scripts/backup-iris.sh`.
set -euo pipefail

cd "$(dirname "$0")/.."
CONTAINER="${IRIS_CONTAINER:-todo-iris}"
INSTANCE="${IRIS_INSTANCE:-IRIS}"
BACKUP_DIR="${BACKUP_DIR:-$PWD/backups}"
KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"
FREEZE_TIMEOUT="${FREEZE_TIMEOUT:-1800}"   # secondes : dégel automatique d'IRIS si le script meurt
STAMP="$(date +%Y%m%d-%H%M%S)"
ARCHIVE="iris-data-$STAMP.tar.zst"
SNAP="todo-iris-snap-$STAMP"   # volume temporaire
TOOLS_IMAGE=todo-backup-tools  # alpine + zstd, construite une fois

log() { echo "[$(date '+%F %T')] $*"; }

docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true \
  || { log "ERREUR : le container $CONTAINER ne tourne pas"; exit 1; }

# Nom réel du volume monté sur /iris (dépend du nom du projet compose)
VOLUME="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/iris"}}{{.Name}}{{end}}{{end}}' "$CONTAINER")"
[ -n "$VOLUME" ] || { log "ERREUR : volume monté sur /iris introuvable"; exit 1; }
IMAGE="$(docker inspect -f '{{.Config.Image}}' "$CONTAINER")"   # image déjà présente : pas de pull

mkdir -p "$BACKUP_DIR"

docker image inspect "$TOOLS_IMAGE" >/dev/null 2>&1 || {
  log "Construction de l'image $TOOLS_IMAGE (une seule fois)"
  printf 'FROM alpine:latest\nRUN apk add --no-cache zstd tar\n' | docker build -q -t "$TOOLS_IMAGE" - >/dev/null
}

FROZEN=0
thaw() {
  [ "$FROZEN" = 1 ] || return 0
  log "Dégel des écritures (iris thaw $INSTANCE)"
  if docker exec "$CONTAINER" iris thaw "$INSTANCE"; then
    FROZEN=0
  else
    log "ERREUR CRITIQUE : iris thaw a échoué — exécuter manuellement : docker exec $CONTAINER iris thaw $INSTANCE"
  fi
}
cleanup() { thaw; docker volume rm -f "$SNAP" >/dev/null 2>&1 || true; }
trap cleanup EXIT INT TERM

log "Gel des écritures (iris freeze $INSTANCE) sur $CONTAINER"
docker exec "$CONTAINER" iris freeze "$INSTANCE" "timeout=$FREEZE_TIMEOUT" || { log "ERREUR : iris freeze a échoué"; exit 1; }
FROZEN=1

log "Snapshot du volume $VOLUME -> volume temporaire $SNAP (cp -a)"
docker volume create "$SNAP" >/dev/null
docker run --rm --user root --entrypoint cp \
  -v "$VOLUME":/iris:ro -v "$SNAP":/snap \
  "$IMAGE" -a /iris/. /snap/

thaw

log "Compression (zstd -T0) -> $BACKUP_DIR/$ARCHIVE"
docker run --rm -v "$SNAP":/snap:ro -v "$BACKUP_DIR":/backup "$TOOLS_IMAGE" \
  sh -c 'tar cf - -C /snap . | zstd -T0 -3 -q -o "/backup/$0.part"' "$ARCHIVE"
mv "$BACKUP_DIR/$ARCHIVE.part" "$BACKUP_DIR/$ARCHIVE"
docker volume rm "$SNAP" >/dev/null

log "Vérification de l'archive"
docker run --rm -v "$BACKUP_DIR":/backup:ro "$TOOLS_IMAGE" sh -c 'zstd -dc "/backup/$0" | tar tf - >/dev/null' "$ARCHIVE"
log "OK : $BACKUP_DIR/$ARCHIVE ($(du -h "$BACKUP_DIR/$ARCHIVE" | cut -f1))"

log "Rotation : suppression des sauvegardes de plus de $KEEP_DAYS jours"
find "$BACKUP_DIR" -name 'iris-data-*.tar.*' -mtime +"$KEEP_DAYS" -print -delete
