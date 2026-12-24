#!/usr/bin/env bash
# Prueba la app en un navegador de móvil contra un Postgres local vacío. Nunca contra Supabase.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${PGHOST:-}" in *supabase*) echo "Esto no se pasa nunca en Supabase."; exit 1;; esac
export BD="rutas_app_$$"
createdb "$BD"; trap 'dropdb --force "$BD"' EXIT
for f in pruebas/base-simulada.sql datos/cambios/*.sql; do PGOPTIONS='-c client_min_messages=warning' psql -qX -v ON_ERROR_STOP=1 -d "$BD" -f "$f"; done
node pruebas/app.test.js
