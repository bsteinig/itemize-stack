#!/bin/sh
set -e

# Apply pending migrations before starting; a failure prevents startup.
echo "Running database migrations..."
pnpm run db:migrate

exec "$@"
