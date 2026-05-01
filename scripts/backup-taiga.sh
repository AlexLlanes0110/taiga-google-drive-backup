#!/usr/bin/env bash
set -Eeuo pipefail

APP_NAME="${APP_NAME:-taiga}"
BACKUP_PREFIX="${BACKUP_PREFIX:-weekly}"
TS="$(date +%Y%m%d-%H%M%S)"

LOCAL_BASE="${LOCAL_BASE:-/var/backups/taiga}"
BACKUP_DIR="${LOCAL_BASE}/${BACKUP_PREFIX}-${TS}"

TAIGA_DATA_DIR="${TAIGA_DATA_DIR:-/path/to/taiga/data}"
TAIGA_CONFIG_DIR="${TAIGA_CONFIG_DIR:-/path/to/taiga/docker}"

REMOTE_BASE="${REMOTE_BASE:-}"
REMOTE_DIR="${REMOTE_BASE}/${BACKUP_PREFIX}-${TS}"

RETENTION_COUNT="${RETENTION_COUNT:-2}"

DB_CONTAINER_NAME="${DB_CONTAINER_NAME:-}"
DB_CONTAINER_PATTERN="${DB_CONTAINER_PATTERN:-taiga.*db|postgres}"

if [[ "$(id -u)" -eq 0 ]]; then
  SUDO=""
  LOCK_FILE="${LOCK_FILE:-/run/taiga-backup.lock}"
else
  SUDO="sudo"
  LOCK_FILE="${LOCK_FILE:-/tmp/taiga-backup.lock}"
fi

if [[ -n "${RCLONE_CONFIG:-}" ]]; then
  export RCLONE_CONFIG
fi

log() {
  echo "[$(date -Is)] $*"
}

fail() {
  log "ERROR: $*"
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"
}

validate_config() {
  require_command docker
  require_command rclone
  require_command tar
  require_command gzip
  require_command sha256sum
  require_command flock
  require_command du
  require_command awk
  require_command sort
  require_command sed
  require_command grep
  require_command head

  if [[ "$(id -u)" -ne 0 ]]; then
    require_command sudo
  fi

  [[ -n "$REMOTE_BASE" ]] || fail "REMOTE_BASE is required. Example: gdrive:Backups/Taiga"

  [[ -d "$TAIGA_DATA_DIR" ]] || fail "TAIGA_DATA_DIR does not exist: $TAIGA_DATA_DIR"
  [[ -d "$TAIGA_DATA_DIR/media" ]] || fail "Missing media directory: $TAIGA_DATA_DIR/media"
  [[ -d "$TAIGA_DATA_DIR/static" ]] || fail "Missing static directory: $TAIGA_DATA_DIR/static"
  [[ -d "$TAIGA_CONFIG_DIR" ]] || fail "TAIGA_CONFIG_DIR does not exist: $TAIGA_CONFIG_DIR"

  if [[ -n "${RCLONE_CONFIG:-}" ]]; then
    [[ -f "$RCLONE_CONFIG" ]] || fail "RCLONE_CONFIG file does not exist: $RCLONE_CONFIG"
  fi

  [[ "$RETENTION_COUNT" =~ ^[0-9]+$ ]] || fail "RETENTION_COUNT must be a number"
}

detect_db_container() {
  if [[ -n "$DB_CONTAINER_NAME" ]]; then
    echo "$DB_CONTAINER_NAME"
    return 0
  fi

  $SUDO docker ps --format '{{.Names}}' \
    | grep -Ei "$DB_CONTAINER_PATTERN" \
    | head -n1 \
    || true
}

cleanup_on_error() {
  local line="$1"
  log "ERROR on line $line"
  log "Local backup directory was kept for inspection if it was already created: $BACKUP_DIR"
}

trap 'cleanup_on_error "$LINENO"; exit 1' ERR

exec 9>"$LOCK_FILE"
flock -n 9 || fail "Another backup is already running"

validate_config

log "Starting ${APP_NAME} backup: $TS"

DB_CONT="$(detect_db_container)"

if [[ -z "$DB_CONT" ]]; then
  fail "PostgreSQL container not found. Set DB_CONTAINER_NAME or DB_CONTAINER_PATTERN."
fi

log "Using DB container: $DB_CONT"

$SUDO mkdir -p "$BACKUP_DIR"
$SUDO chown "$(id -un):$(id -gn)" "$BACKUP_DIR"

log "Checking PostgreSQL readiness"
$SUDO docker exec "$DB_CONT" sh -lc '
pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"
'

log "Dumping PostgreSQL"
$SUDO docker exec "$DB_CONT" sh -lc '
pg_dump \
  -U "$POSTGRES_USER" \
  -d "$POSTGRES_DB" \
  --clean \
  --if-exists \
  --no-owner \
  --no-privileges
' | gzip -9 > "$BACKUP_DIR/${APP_NAME}-db-$TS.sql.gz"

gzip -t "$BACKUP_DIR/${APP_NAME}-db-$TS.sql.gz"

log "Archiving media/static"
$SUDO tar -C "$TAIGA_DATA_DIR" \
  --exclude='db' \
  --exclude='restore-taiga-db-*.log' \
  -czf "$BACKUP_DIR/${APP_NAME}-files-$TS.tar.gz" \
  media static

$SUDO chown "$(id -un):$(id -gn)" "$BACKUP_DIR/${APP_NAME}-files-$TS.tar.gz"
gzip -t "$BACKUP_DIR/${APP_NAME}-files-$TS.tar.gz"

log "Archiving config without secrets"
$SUDO tar -C "$TAIGA_CONFIG_DIR" \
  --exclude='.env' \
  --exclude='*.env' \
  --exclude='.git' \
  -czf "$BACKUP_DIR/${APP_NAME}-config-$TS.tar.gz" \
  .

$SUDO chown "$(id -un):$(id -gn)" "$BACKUP_DIR/${APP_NAME}-config-$TS.tar.gz"
gzip -t "$BACKUP_DIR/${APP_NAME}-config-$TS.tar.gz"

log "Generating checksums"
cd "$BACKUP_DIR"
sha256sum *.gz > SHA256SUMS

BACKUP_SIZE="$(du -sh "$BACKUP_DIR" | awk '{print $1}')"
log "Local backup size: $BACKUP_SIZE"

log "Uploading to remote: $REMOTE_DIR"
rclone copy "$BACKUP_DIR" "$REMOTE_DIR" --stats 30s

log "Checking remote copy with size-only validation"
rclone check "$BACKUP_DIR" "$REMOTE_DIR" --size-only

log "Removing local backup after successful upload"
cd /
$SUDO rm -rf "$BACKUP_DIR"

log "Applying remote retention: keeping last $RETENTION_COUNT ${BACKUP_PREFIX} backups"

if (( RETENTION_COUNT > 0 )); then
  mapfile -t BACKUPS < <(
    rclone lsf "$REMOTE_BASE" --dirs-only \
      | sed 's#/$##' \
      | awk -v prefix="$BACKUP_PREFIX" 'index($0, prefix "-") == 1' \
      | sort
  )

  BACKUP_COUNT="${#BACKUPS[@]}"

  if (( BACKUP_COUNT > RETENTION_COUNT )); then
    DELETE_COUNT=$((BACKUP_COUNT - RETENTION_COUNT))

    for ((i=0; i<DELETE_COUNT; i++)); do
      OLD_BACKUP="${BACKUPS[$i]}"
      log "Deleting old remote backup: ${REMOTE_BASE}/${OLD_BACKUP}"
      rclone purge "${REMOTE_BASE}/${OLD_BACKUP}"
    done
  else
    log "No old ${BACKUP_PREFIX} backups to delete"
  fi
else
  log "Remote retention disabled because RETENTION_COUNT=0"
fi

log "Backup completed successfully: $TS"
