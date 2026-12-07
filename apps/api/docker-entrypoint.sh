#!/bin/sh
# Boot order for the API container: the schema must exist before the app starts,
# and migrations need the owner role (the API role has no CREATE on `public`).
#
# MIGRATE_ON_START=true is set by docker-compose for local parity. In a real
# deployment migrations are a separate release step, so the default is false.
set -e

if [ "${MIGRATE_ON_START:-false}" = "true" ]; then
  echo "applying migrations as DATABASE_ADMIN_URL…"
  node dist/db/migrate-cli.js
fi

exec node dist/main.js
