#!/usr/bin/env bash
set -Eeuo pipefail

REPO_URL="https://github.com/abesskamer237/ENSPY_Server_v2.1.2_FIXED.git"
BRANCH="main"
APP_DIR="/opt/enspy"

log(){ printf '\n\033[1;36m[ENSPY]\033[0m %s\n' "$*"; }
fail(){ printf '\n\033[1;31m[ENSPY][ERREUR]\033[0m %s\n' "$*" >&2; exit 1; }
trap 'fail "Échec à la ligne $LINENO. Consultez: cd $APP_DIR && docker compose logs --tail=100 api nginx db-init"' ERR

[[ $EUID -eq 0 ]] || fail "Lancez ce script avec sudo/root."

export DEBIAN_FRONTEND=noninteractive

log "Vérification des prérequis"
command -v curl >/dev/null 2>&1 || { apt-get update -y && apt-get install -y curl ca-certificates; }
command -v git >/dev/null 2>&1 || { apt-get update -y && apt-get install -y git; }

if ! command -v docker >/dev/null 2>&1; then
  log "Installation de Docker"
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
fi

command -v docker >/dev/null 2>&1 || fail "Docker n'est pas disponible."
docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 n'est pas disponible."

if [ -d "$APP_DIR/.git" ]; then
  log "Dépôt déjà présent : mise à jour"
  git -C "$APP_DIR" fetch origin "$BRANCH"
  git -C "$APP_DIR" checkout "$BRANCH"
  git -C "$APP_DIR" pull --ff-only origin "$BRANCH"
else
  log "Clonage du dépôt GitHub"
  mkdir -p "$(dirname "$APP_DIR")"
  if [ -e "$APP_DIR" ] && [ "$(find "$APP_DIR" -mindepth 1 -maxdepth 1 | wc -l)" -gt 0 ]; then
    fail "$APP_DIR existe déjà et n'est pas un dépôt Git. Sauvegardez-le ou déplacez-le avant de relancer."
  fi
  git clone --branch "$BRANCH" --depth 1 "$REPO_URL" "$APP_DIR"
fi

cd "$APP_DIR"

if [ ! -f .env ]; then
  log "Création du fichier .env"
  cp .env.example .env
  POSTGRES_PASSWORD="$(openssl rand -hex 24 2>/dev/null || tr -dc 'A-Za-z0-9' </dev/urandom | head -c 48)"
  JWT_SECRET="$(openssl rand -hex 32 2>/dev/null || tr -dc 'A-Za-z0-9' </dev/urandom | head -c 64)"
  sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$POSTGRES_PASSWORD|" .env
  sed -i "s|^JWT_SECRET=.*|JWT_SECRET=$JWT_SECRET|" .env
  chmod 600 .env
else
  log ".env existant conservé"
fi

# Refuse explicit placeholders instead of deploying with insecure defaults.
grep -Eq '^POSTGRES_PASSWORD=.{12,}$' .env || fail "POSTGRES_PASSWORD absent ou trop court dans .env"
grep -Eq '^JWT_SECRET=.{32,}$' .env || fail "JWT_SECRET absent ou trop court dans .env"

log "Construction et démarrage des services"
docker compose pull postgres nginx
docker compose build --pull api
docker compose up -d postgres db-init api nginx

log "Attente de l'API"
for i in $(seq 1 30); do
  if curl -fsS --max-time 5 http://127.0.0.1/api/healthz | grep -q '"status"'; then
    break
  fi
  sleep 2
  [ "$i" -lt 30 ] || fail "L'API ne répond pas sur /api/healthz"
done

log "État des conteneurs"
docker compose ps

log "API opérationnelle"
curl -fsS http://127.0.0.1/api/healthz || true
printf '\n'

cat <<MSG

============================================
 ENSPY SERVER — DÉPLOIEMENT TERMINÉ
============================================

Répertoire : $APP_DIR
API locale : http://127.0.0.1/api/healthz
Dashboard  : http://<IP_DU_VPS>/

Commandes utiles :
  cd $APP_DIR
  docker compose ps
  docker compose logs -f api

Mise à jour :
  curl -fsSL https://raw.githubusercontent.com/abesskamer237/ENSPY_Server_v2.1.2_FIXED/main/update.sh | sudo bash

IMPORTANT :
- Configurez HTTPS avant de connecter l'application Android en production.
- Ne publiez jamais le fichier $APP_DIR/.env.
- Changez immédiatement le compte admin initial indiqué dans le README.
============================================
MSG
