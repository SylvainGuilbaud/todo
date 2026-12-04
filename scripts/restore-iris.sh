#!/usr/bin/env bash
# Décompression / restauration d'une sauvegarde créée par scripts/backup-iris.sh (.tar.zst, ou ancien .tar.gz).
#
# Usage :
#   scripts/restore-iris.sh ARCHIVE                  extrait dans ./backups/restore-<nom> (sans toucher à IRIS)
#   scripts/restore-iris.sh ARCHIVE --extract DIR    extrait dans DIR
#   scripts/restore-iris.sh ARCHIVE --volume [--yes] REMPLACE le contenu du volume iris-data (container arrêté)
# Variables : IRIS_CONTAINER (défaut todo-iris), VOLUME (défaut : volume monté sur /iris du container)
set -euo pipefail

cd "$(dirname "$0")/.."
CONTAINER="${IRIS_CONTAINER:-todo-iris}"
TOOLS_IMAGE=todo-backup-tools
log() { echo "[$(date '+%F %T')] $*"; }
usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-1}"; }

[ $# -ge 1 ] || usage
case "$1" in -h|--help) usage 0;; esac
ARCHIVE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; shift
[ -f "$ARCHIVE" ] || { log "ERREUR : archive introuvable : $ARCHIVE"; exit 1; }

MODE=extract; DEST=""; YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --extract) MODE=extract; DEST="${2:?--extract demande un répertoire}"; shift 2;;
    --volume)  MODE=volume; shift;;
    --yes)     YES=1; shift;;
    *) usage;;
  esac
done

case "$ARCHIVE" in
  *.tar.zst) UNPACK='zstd -dc -T0 "/archive/$0"';;
  *.tar.gz)  UNPACK='gzip -dc "/archive/$0"';;
  *) log "ERREUR : extension non gérée (attendu .tar.zst ou .tar.gz)"; exit 1;;
esac

docker image inspect "$TOOLS_IMAGE" >/dev/null 2>&1 || {
  log "Construction de l'image $TOOLS_IMAGE (une seule fois)"
  printf 'FROM alpine:latest\nRUN apk add --no-cache zstd tar\n' | docker build -q -t "$TOOLS_IMAGE" - >/dev/null
}
ADIR="$(dirname "$ARCHIVE")"; ANAME="$(basename "$ARCHIVE")"

if [ "$MODE" = extract ]; then
  NAME="${ANAME%.tar.*}"
  DEST="${DEST:-$PWD/backups/restore-${NAME#iris-data-}}"
  mkdir -p "$DEST"
  DEST="$(cd "$DEST" && pwd)"
  [ -z "$(ls -A "$DEST")" ] || { log "ERREUR : $DEST n'est pas vide"; exit 1; }
  log "Extraction de $ANAME -> $DEST"
  docker run --rm -v "$ADIR":/archive:ro -v "$DEST":/dest "$TOOLS_IMAGE" \
    sh -c "$UNPACK | tar xpf - -C /dest" "$ANAME"
  log "OK : $DEST"
  exit 0
fi

# --- restauration dans le volume ---
if docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null | grep -q true; then
  log "ERREUR : $CONTAINER tourne. Arrêtez-le proprement d'abord : docker compose stop iris"; exit 1
fi
VOLUME="${VOLUME:-$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/iris"}}{{.Name}}{{end}}{{end}}' "$CONTAINER" 2>/dev/null || true)}"
[ -n "$VOLUME" ] || { log "ERREUR : volume introuvable (container $CONTAINER absent ?) — définir VOLUME=<nom>"; exit 1; }

if [ "$YES" != 1 ]; then
  echo "ATTENTION : le contenu du volume '$VOLUME' sera ENTIÈREMENT remplacé par $ANAME."
  read -r -p "Taper le nom du volume pour confirmer : " ANSWER
  [ "$ANSWER" = "$VOLUME" ] || { log "Annulé"; exit 1; }
fi

log "Restauration de $ANAME -> volume $VOLUME"
docker run --rm -v "$ADIR":/archive:ro -v "$VOLUME":/iris "$TOOLS_IMAGE" \
  sh -c "find /iris -mindepth 1 -delete && $UNPACK | tar xpf - -C /iris" "$ANAME"
log "OK. Redémarrer : docker compose start iris (IRIS rejouera le journal au démarrage)"
