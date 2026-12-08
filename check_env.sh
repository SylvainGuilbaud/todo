#!/usr/bin/env bash
#
# check_env.sh : relève l'environnement IRIS de ce dépôt (conteneur todo-iris) : bases, journaux,
# WIJ, volume Docker, prérequis de scripts/backup-iris.sh. LECTURE SEULE : ne modifie rien,
# ne gèle pas IRIS, ne crée aucun snapshot.
#
# Deux modes (détectés automatiquement) :
#   - sur l'hôte (cas normal) : relève le conteneur via `docker exec`, puis contrôle l'hôte
#     (docker, répertoire de sauvegarde, image d'outils, planification, dernière sauvegarde) ;
#   - dans le conteneur (IRIS_IN_CONTAINER=1, ou /.dockerenv) : relève seulement l'instance.
#
# Usage : ./check_env.sh                       (hôte, conteneur todo-iris)
#         IRIS_CONTAINER=autre ./check_env.sh
#         BACKUP_DIR=/mnt/backup ./check_env.sh
#         ./check_env.sh /chemin/vers/iris.cpf (instance locale, sans Docker : IRIS_LOCAL=1)
#         docker exec -i todo-iris bash -s -- /iris/data/iris.cpf < check_env.sh   (conteneur seul)
#
# Code de sortie : 0 = rien de bloquant, 1 = au moins un point bloquant.

set -o pipefail

IRIS_HOME="${IRIS_HOME:-/usr/irissys}"
CONTAINER="${IRIS_CONTAINER:-todo-iris}"
INSTANCE="${IRIS_INSTANCE:-IRIS}"
# Dans le conteneur, ISC_DATA_DIRECTORY=/iris/data (voir docker-compose.yml) : iris.cpf y est
if [[ -n "${ISC_DATA_DIRECTORY:-}" ]]; then CPF_DEFAULT="$ISC_DATA_DIRECTORY/iris.cpf"; else CPF_DEFAULT="$IRIS_HOME/iris.cpf"; fi
CPF="${1:-$CPF_DEFAULT}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)"
BACKUP_DIR="${BACKUP_DIR:-$REPO_DIR/backups}"
OS="$(uname -s)"
# Conteneur Docker : IRIS_IN_CONTAINER=1 pour forcer
if [[ -z "${IRIS_IN_CONTAINER:-}" ]]; then
  if [[ -f /.dockerenv ]] || grep -qE 'docker|containerd|kubepods' /proc/1/cgroup 2>/dev/null; then IRIS_IN_CONTAINER=1; else IRIS_IN_CONTAINER=0; fi
fi

BLOCK=0; WARN=0
ok()    { printf '  [ OK ] %s\n' "$*"; }
warn()  { printf '  [WARN] %s\n' "$*"; WARN=$((WARN + 1)); }
bad()   { printf '  [FAIL] %s\n' "$*"; BLOCK=$((BLOCK + 1)); }
title() { printf '\n== %s ==\n' "$*"; }

hs() {  # octets -> taille lisible
  awk -v b="${1:-0}" 'BEGIN{split("o Ko Mo Go To",u," ");i=1;while(b>=1024&&i<5){b/=1024;i++}printf "%.1f %s",b,u[i]}'
}
size_of() {  # taille en octets d'un fichier ou dossier (0 si absent)
  [[ -e "$1" ]] || { echo 0; return; }
  local o
  if o="$(du -sb "$1" 2>/dev/null)"; then echo "${o%%[[:space:]]*}"
  else o="$(du -sk "$1" 2>/dev/null | cut -f1)"; echo $(( ${o:-0} * 1024 )); fi
}
avail_of() {  # octets libres sur le volume qui porte $1
  local o
  if o="$(df -B1 --output=avail "$1" 2>/dev/null | tail -1 | tr -d ' ')" && [[ -n "$o" ]]; then echo "$o"
  else df -Pk "$1" 2>/dev/null | awk 'NR==2{print $4*1024}'; fi
}
mp_of() {  # point de montage qui porte $1
  findmnt -T "$1" -no TARGET 2>/dev/null || df -P "$1" 2>/dev/null | awk 'NR==2{print $NF}'
}
fs_of() {  # système de fichiers d'un point de montage
  findmnt -no FSTYPE "$1" 2>/dev/null \
    || mount 2>/dev/null | awk -v m="$1" '$3==m{t=$4; gsub(/[(,]/,"",t); print t; exit}' | grep . \
    || echo "?"
}
src_of() { findmnt -no SOURCE "$1" 2>/dev/null || df -P "$1" 2>/dev/null | awk 'NR==2{print $1}'; }
snap_of() {  # type de snapshot utilisable par les scripts : lvm | zfs | btrfs | aucun
  local mp="$1" fstype src
  fstype="$(fs_of "$mp")"; src="$(src_of "$mp")"
  case "$fstype" in
    zfs)   echo zfs ;;
    btrfs) echo btrfs ;;
    *)     if command -v lvs >/dev/null 2>&1 && [[ -n "$(lvs --noheadings -o lv_name "$src" 2>/dev/null | tr -d ' ')" ]]; then
             echo lvm
           else
             echo aucun
           fi ;;
  esac
}

# Volumes : deux tableaux parallèles (compatible bash 3.2, pas de tableau associatif)
VOL_MPS=(); VOL_BYTES=(); TOTAL=0; VOL_LAST=""
add_vol() {  # $1 = chemin, $2 = octets
  local mp i found=-1; mp="$(mp_of "$1")"; [[ -z "$mp" ]] && mp="?"
  for i in "${!VOL_MPS[@]}"; do [[ "${VOL_MPS[$i]}" == "$mp" ]] && found=$i; done
  if (( found < 0 )); then VOL_MPS+=("$mp"); VOL_BYTES+=("$2"); else VOL_BYTES[$found]=$(( ${VOL_BYTES[$found]} + $2 )); fi
  TOTAL=$(( TOTAL + $2 )); VOL_LAST="$mp"
}

### 0. Hôte : délégation au conteneur ###########################################
HOST_MODE=0
if (( ! IRIS_IN_CONTAINER )) && [[ -z "${IRIS_LOCAL:-}" ]] && [[ $# -eq 0 ]]; then
  title "Hôte Docker"
  if ! command -v docker >/dev/null 2>&1; then
    bad "docker introuvable sur l'hôte (IRIS_LOCAL=1 pour relever une instance locale)"; exit 1
  fi
  if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" != true ]]; then
    bad "le conteneur $CONTAINER ne tourne pas (./up.sh)"; exit 1
  fi
  ok "conteneur $CONTAINER en marche (image $(docker inspect -f '{{.Config.Image}}' "$CONTAINER"))"
  HOST_MODE=1
  VOLUME="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/iris"}}{{.Name}}{{end}}{{end}}' "$CONTAINER")"
  [[ -n "$VOLUME" ]] && ok "volume Docker monté sur /iris : $VOLUME" || bad "aucun volume monté sur /iris dans $CONTAINER"
  docker exec -i -e IRIS_IN_CONTAINER=1 "$CONTAINER" bash -s -- "${ISC_DATA_DIRECTORY:-/iris/data}/iris.cpf" < "${BASH_SOURCE[0]:-$0}"
  RC_CONT=$?
  IRIS_BYTES="$(docker exec "$CONTAINER" du -sb /iris 2>/dev/null | cut -f1)"; IRIS_BYTES="${IRIS_BYTES:-0}"

  title "Hôte : sauvegarde (scripts/backup-iris.sh)"
  for f in scripts/backup-iris.sh scripts/restore-iris.sh scripts/backup-iris_BackupGeneral.sh; do
    [[ -x "$REPO_DIR/$f" ]] && ok "$f exécutable" || warn "$f absent ou non exécutable"
  done
  if mkdir -p "$BACKUP_DIR" 2>/dev/null && [[ -w "$BACKUP_DIR" ]]; then
    av="$(avail_of "$BACKUP_DIR")"
    ok "BACKUP_DIR $BACKUP_DIR inscriptible ($(hs "$av") libres sur l'hôte)"
    # archive zstd -3 : bien en deçà de la taille brute ; le volume temporaire de snapshot vit dans la VM Docker
    (( av >= IRIS_BYTES )) || warn "moins de place que la taille brute du volume ($(hs "$IRIS_BYTES")) : l'archive compressée risque de ne pas tenir"
  else
    bad "BACKUP_DIR $BACKUP_DIR non inscriptible"
  fi
  docker image inspect todo-backup-tools >/dev/null 2>&1 \
    && ok "image d'outils todo-backup-tools présente (alpine + zstd)" \
    || echo "  [ -- ] image todo-backup-tools absente : construite au premier lancement de backup-iris.sh"
  last="$(ls -1t "$BACKUP_DIR"/iris-data-*.tar.* 2>/dev/null | head -1)"
  if [[ -n "$last" ]]; then
    age=$(( ( $(date +%s) - $(stat -c %Y "$last" 2>/dev/null || stat -f %m "$last") ) / 3600 ))
    (( age <= 36 )) && ok "dernière sauvegarde : $(basename "$last") (il y a ${age} h)" \
                    || warn "dernière sauvegarde : $(basename "$last") (il y a ${age} h, > 36 h)"
  else
    warn "aucune sauvegarde dans $BACKUP_DIR"
  fi
  if crontab -l 2>/dev/null | grep -q 'backup-iris' || launchctl list 2>/dev/null | grep -qi 'backup-iris'; then
    ok "sauvegarde planifiée (cron ou launchd)"
  else
    warn "aucune planification de backup-iris.sh trouvée (cron/launchd, voir README)"
  fi
  echo
  echo "Bilan hôte : $BLOCK point(s) bloquant(s), $WARN avertissement(s) (conteneur : code $RC_CONT)."
  exit $(( (BLOCK > 0 || RC_CONT != 0) ? 1 : 0 ))
fi

### 1. Fichier iris.cpf ########################################################
title "Fichier iris.cpf"
if [[ ! -r "$CPF" ]]; then
  bad "$CPF introuvable ou illisible (passer le chemin en argument, ou IRIS_HOME=...)"
  exit 1
fi
ok "$CPF"
(( IRIS_IN_CONTAINER )) && ok "relevé dans le conteneur ; la sauvegarde (freeze + copie du volume) se pilote depuis l'hôte"
(( IRIS_IN_CONTAINER )) || [[ "$OS" == Linux ]] || warn "plateforme $OS : rapport indicatif"

# Même lecture que dans les scripts de sauvegarde
DB_LINES=(); JRN_DIRS=()
while IFS= read -r l; do [[ -n "$l" ]] && DB_LINES+=("$l"); done < <(awk '
  /^\[/ {s=($0=="[Databases]"); next}
  s && /=/ {split($0,a,"="); split(a[2],b,","); print a[1] "\t" b[1]}' "$CPF")
while IFS= read -r l; do [[ -n "$l" ]] && JRN_DIRS+=("$l"); done < <(awk -F= '
  /^\[/ {s=($0=="[Journal]"); next}
  s && ($1=="CurrentDirectory" || $1=="AlternateDirectory") && $2!="" {print $1 "\t" $2}' "$CPF")
WIJ_DIR="$(awk -F= '/^\[/ {s=($0=="[config]"); next} s && $1=="wijdir" {print $2}' "$CPF")"
WIJ_FILE="${WIJ_DIR:-$(dirname "$CPF")/mgr}/IRIS.WIJ"
WIJ_FILE="${WIJ_FILE//\/\//\/}"

### 2. Bases de données ########################################################
title "Bases de données ([Databases])"
printf '  %-18s %-40s %-10s %s\n' NOM RÉPERTOIRE TAILLE VOLUME
(( ${#DB_LINES[@]} )) || bad "Aucune base trouvée dans [Databases]"
for l in "${DB_LINES[@]}"; do
  name="${l%%$'\t'*}"; dir="${l#*$'\t'}"; dat="${dir%/}/IRIS.DAT"
  if [[ -f "$dat" ]]; then
    sz="$(size_of "$dat")"; add_vol "$dat" "$sz"
    printf '  %-18s %-40s %-10s %s\n' "$name" "${dir%/}" "$(hs "$sz")" "$VOL_LAST"
  else
    printf '  %-18s %-40s %-10s %s\n' "$name" "${dir%/}" "-" "(IRIS.DAT absent)"
    [[ "$name" == IRISTEMP || "$name" == IRISLOCALDATA ]] || warn "IRIS.DAT introuvable pour $name ($dat)"
  fi
done
if (( ${#DB_LINES[@]} )) && printf '%s\n' "${DB_LINES[@]}" | grep -q '^IRISTEMP'; then
  warn "IRISTEMP est listée : base temporaire, recréée au démarrage ; elle est quand même copiée par backup-iris.sh (copie du volume entier)"
fi

### 3. Journaux ##################################################################
title "Journaux transactionnels ([Journal])"
(( ${#JRN_DIRS[@]} )) || bad "Aucun répertoire de journal (CurrentDirectory / AlternateDirectory)"
SEEN_JRN=""
for l in "${JRN_DIRS[@]}"; do
  key="${l%%$'\t'*}"; dir="${l#*$'\t'}"
  if [[ -d "$dir" ]]; then
    if [[ "$SEEN_JRN" == *"|${dir%/}|"* ]]; then   # même répertoire déjà compté (Current = Alternate)
      printf '  %-22s %-30s %s\n' "$key" "${dir%/}" "(identique à un répertoire déjà compté)"; continue
    fi
    SEEN_JRN+="|${dir%/}|"
    sz="$(size_of "$dir")"; add_vol "$dir" "$sz"
    printf '  %-22s %-30s %-10s %s\n' "$key" "${dir%/}" "$(hs "$sz")" "$VOL_LAST"
  else
    printf '  %-22s %-30s %s\n' "$key" "${dir%/}" "(introuvable)"
    bad "Répertoire de journal introuvable : $dir"
  fi
done

### 4. WIJ et iris.cpf ############################################################
title "WIJ et configuration"
if [[ -f "$WIJ_FILE" ]]; then
  sz="$(size_of "$WIJ_FILE")"; add_vol "$WIJ_FILE" "$sz"
  printf '  %-12s %-40s %-10s %s\n' "IRIS.WIJ" "$WIJ_FILE" "$(hs "$sz")" "$VOL_LAST"
else
  printf '  %-12s %-40s %s\n' "IRIS.WIJ" "$WIJ_FILE" "(introuvable)"
  bad "IRIS.WIJ introuvable : $WIJ_FILE"
fi
sz="$(size_of "$CPF")"; add_vol "$CPF" "$sz"
printf '  %-12s %-40s %-10s %s\n' "iris.cpf" "$CPF" "$(hs "$sz")" "$VOL_LAST"

### 5. Volumes et snapshots #######################################################
title "Volumes qui portent les fichiers IRIS"
printf '  %-22s %-10s %-10s %-10s %-9s %s\n' "POINT DE MONTAGE" "FS" "IRIS" "LIBRE" "SNAPSHOT" "PÉRIPHÉRIQUE"
SNAP_OK=1
for i in "${!VOL_MPS[@]}"; do
  mp="${VOL_MPS[$i]}"; snap="$(snap_of "$mp")"
  [[ "$snap" == aucun ]] && SNAP_OK=0
  printf '  %-22s %-10s %-10s %-10s %-9s %s\n' "$mp" "$(fs_of "$mp")" "$(hs "${VOL_BYTES[$i]}")" \
    "$(hs "$(avail_of "$mp")")" "$snap" "$(src_of "$mp")"
done
if (( IRIS_IN_CONTAINER )); then
  ok "snapshot LVM/ZFS/btrfs sans objet : backup-iris.sh gèle IRIS (iris freeze) puis copie le volume Docker (cp -a)"
elif (( SNAP_OK )); then
  ok "Tous les volumes sont snapshotables"
else
  warn "Au moins un volume n'est ni LVM, ni ZFS, ni btrfs (sans incidence pour backup-iris.sh : copie du volume)"
fi
if command -v vgs >/dev/null 2>&1; then
  echo "  Espace libre dans les groupes de volumes LVM :"
  vgs --noheadings -o vg_name,vg_size,vg_free 2>/dev/null | sed 's/^/    /'
fi

### 6. Dimensionnement ##############################################################
title "Dimensionnement"
echo "  Taille totale des fichiers IRIS     : $(hs "$TOTAL")"
echo "  Volume temporaire de snapshot       : $(hs "$TOTAL") (dans la VM Docker, supprimé après compression)"
echo "  Archive zstd -3 dans BACKUP_DIR     : bien en deçà ; prévoir ~$(hs "$TOTAL") par jour x BACKUP_KEEP_DAYS au pire"

### 7. Outils et IRIS ################################################################
title "Environnement"
for c in awk; do command -v "$c" >/dev/null 2>&1 && ok "$c" || bad "$c absent"; done
if (( ! IRIS_IN_CONTAINER )); then
  for c in rsync ssh; do command -v "$c" >/dev/null 2>&1 && ok "$c" || warn "$c absent"; done
fi
for c in flock mountpoint findmnt timeout; do   # outils Linux : bloquants seulement sous Linux
  if command -v "$c" >/dev/null 2>&1; then ok "$c"
  elif [[ "$OS" == Linux || $IRIS_IN_CONTAINER == 1 ]]; then bad "$c absent"
  else warn "$c absent (outil Linux, requis par les scripts de sauvegarde)"; fi
done
if (( ! IRIS_IN_CONTAINER )); then
  for c in lvs zfs btrfs; do
    command -v "$c" >/dev/null 2>&1 && ok "$c présent (snapshot possible)" || echo "  [ -- ] $c absent"
  done
fi
if [[ ${EUID:-$(id -u)} -eq 0 ]]; then ok "exécuté en root"
elif (( IRIS_IN_CONTAINER )); then
  [[ "$(id -un)" == irisowner ]] && ok "utilisateur irisowner" || warn "utilisateur $(id -un) (irisowner attendu dans le conteneur)"
else warn "pas root : lvs, vgs, zfs et btrfs peuvent être incomplets (la version 4 exige root)"; fi
# Binaire iris : IRIS_HOME, répertoire du cpf, puis PATH (conteneur : cpf dans /iris-data, binaires dans /usr/irissys)
IRIS_BIN=""
for c in "$IRIS_HOME/bin/iris" "$(dirname "$CPF")/bin/iris" "${ISC_PACKAGE_INSTALLDIR:-/usr/irissys}/bin/iris" "$(command -v iris 2>/dev/null)"; do
  [[ -n "$c" && -x "$c" ]] && { IRIS_BIN="$c"; break; }
done
if [[ -n "$IRIS_BIN" ]]; then
  ok "commande iris : $IRIS_BIN"
  IRIS_HELP="$("$IRIS_BIN" help 2>&1)"
  if grep -qi 'freeze' <<<"$IRIS_HELP"; then ok "iris freeze disponible"; else bad "iris freeze introuvable dans '$IRIS_BIN help' (voir README : API Backup.General.ExternalFreeze)"; fi
  if grep -qi 'thaw' <<<"$IRIS_HELP"; then ok "iris thaw disponible"; else bad "iris thaw introuvable dans '$IRIS_BIN help'"; fi
  "$IRIS_BIN" list 2>/dev/null | grep -E 'instance|directory|status' | head -4 | sed 's/^/    /'
  "$IRIS_BIN" list 2>/dev/null | grep -qi 'running' && ok "instance en marche" || bad "instance non démarrée"
else
  warn "commande iris introuvable (IRIS_HOME ou PATH ?)"
fi

### 8. Verdict ####################################################################
title "Variables pour les scripts"
echo "  IRIS_CONTAINER=$CONTAINER  IRIS_INSTANCE=$INSTANCE  (défauts de backup-iris.sh)"
echo "  Données durables : $(dirname "$CPF") (volume Docker iris-data monté sur /iris)"
echo "  Volumes vus : ${VOL_MPS[*]}"

echo
echo "Bilan : $BLOCK point(s) bloquant(s), $WARN avertissement(s)."
exit $(( BLOCK > 0 ? 1 : 0 ))
