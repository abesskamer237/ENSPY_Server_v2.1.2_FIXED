#!/usr/bin/env bash
# ENSPY — initialisation locale de la base et des données de départ.
set -Eeuo pipefail

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD doit être défini dans .env}"

host="${POSTGRES_HOST:-localhost}"
port="${POSTGRES_PORT:-5432}"
user="${POSTGRES_USER:-enspy}"
database="${POSTGRES_DB:-enspy}"

echo "⏳ Attente de PostgreSQL..."
until PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$host" -p "$port" \
  -U "$user" -d "$database" -c "SELECT 1" >/dev/null 2>&1; do
  sleep 2
done

echo "⏳ Création/vérification des tables..."
PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$host" -p "$port" \
  -U "$user" -d "$database" -v ON_ERROR_STOP=1 \
  -f api/migrations/0000_initial.sql

echo "⏳ Insertion des données initiales..."
PGPASSWORD="$POSTGRES_PASSWORD" psql -h "$host" -p "$port" \
  -U "$user" -d "$database" -v ON_ERROR_STOP=1 -f seed.sql

echo "✅ Base ENSPY initialisée avec succès."
echo "Compte administrateur initial : admin@enspy.cm"
echo "⚠️  Changez immédiatement son mot de passe après la première connexion."
