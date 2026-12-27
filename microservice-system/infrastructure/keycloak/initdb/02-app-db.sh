#!/bin/bash
# Creates the database and the user of the application services.
# Runs by itself only while the volume postgres-data is empty (see the README for
# an existing volume). Running it again is safe: what exists is left as it is.
#
# No `exit` here: PostgreSQL sources a script that is not executable, and `exit`
# would then stop the whole initialisation.
set -euo pipefail

if [ -z "${APP_DB_USER:-}" ] || [ -z "${APP_DB_PASSWORD:-}" ]; then
    echo "[initdb] APP_DB_USER or APP_DB_PASSWORD is not set, no application database created"
else
    # The owner of a database may create tables in its schema public
    # (PostgreSQL 15+), so no GRANT is needed.
    psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
         -v db="${APP_DB_NAME:-microservice_db}" -v usr="$APP_DB_USER" -v pwd="$APP_DB_PASSWORD" <<'SQL'
SELECT format('CREATE USER %I WITH PASSWORD %L', :'usr', :'pwd')
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'usr') \gexec
SELECT format('CREATE DATABASE %I OWNER %I ENCODING ''UTF8''', :'db', :'usr')
 WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'db') \gexec
SQL
    echo "[initdb] application database '${APP_DB_NAME:-microservice_db}' and user '$APP_DB_USER' are ready"
fi
