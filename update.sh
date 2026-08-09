#!/usr/bin/env bash
set -Eeuo pipefail

APP_DIR="/opt/enspy"
BRANCH="main"

log(){ printf '\n\033[1;36m[ENSPY UPDATE]\033[0m %s\n' "$*"; }
fail(){ printf '\n\033[1;31m[ERREUR]\033[0m %s\n' "$*" >&2; exit 1; }
trap 'fail "Échec à la ligne $LINENO. Vérifiez les logs avec: cd $APP_DIR && docker compose logs --tail=100 api nginx db-init"' ERR

[[ $EUID -eq 0 ]] || fail "Lancez avec sudo/root."
[ -d "$APP_DIR/.git" ] || fail "$APP_DIR n'est pas un dépôt ENSPY. Lancez d'abord deploy.sh."
[ -f "$APP_DIR/.env" ] || fail "$APP_DIR/.env est absent."

cd "$APP_DIR"

log "Sauvegarde PostgreSQL avant mise à jour"
BACKUP_DIR="$APP_DIR/backups"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
if docker compose ps --status running postgres 2>/dev/null | grep -q postgres; then
  TS="$(date +%Y%m%d_%H%M%S)"
  docker compose exec -T postgres pg_dump -U enspy -d enspy | gzip > "$BACKUP_DIR/db_${TS}.sql.gz"
  chmod 600 "$BACKUP_DIR/db_${TS}.sql.gz"
fi

log "Mise à jour du code depuis GitHub"
git fetch origin "$BRANCH"
git checkout "$BRANCH"
git pull --ff-only origin "$BRANCH"

log "Reconstruction de l'API"
docker compose build --pull api

docker compose up -d postgres db-init api nginx

log "Vérification de santé"
for i in $(seq 1 30); do
  if curl -fsS --max-time 5 http://127.0.0.1/api/healthz | grep -q '"status"'; then
    log "API OK"
    break
  fi
  sleep 2
  [ "$i" -lt 30 ] || fail "L'API ne répond plus après la mise à jour"
done

docker compose ps
log "Mise à jour terminée"
