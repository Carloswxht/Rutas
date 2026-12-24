#!/usr/bin/env bash
# Prueba la base de Rutas en un Postgres local vacío (PGHOST, PGPORT, PGUSER…). Nunca contra Supabase.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${PGHOST:-}" in *supabase*) echo "Esto no se pasa nunca en Supabase."; exit 1;; esac
BD="rutas_prueba_$$"
createdb "$BD"
trap 'dropdb --force "$BD"' EXIT
sql() { psql -qX -v ON_ERROR_STOP=1 -d "$BD" "$@"; }
sql -f pruebas/base-simulada.sql
# Cada cambio, dos veces: la segunda no debe romper nada.
for f in datos/cambios/*.sql; do PGOPTIONS='-c client_min_messages=warning' sql -f "$f"; PGOPTIONS='-c client_min_messages=warning' sql -f "$f"; done
sql -tA -f pruebas/rutas.test.sql 2>&1 | grep -v '^$' | sed 's/^psql:[^ ]* NOTICE:  //' | tee "/tmp/$BD.txt"

# Dos encargados a la vez, de verdad: 20 conexiones tocan el mismo viaje; solo una puede ganar y ninguna se atasca.
uid() { sql -tA -c "select auth_id from comun.usuarios where email='$1'"; }
g() { sql -tA -c "select prueba.g('$1')"; }
EVA=$(uid eva@prueba.test); EMI=$(uid emilio@prueba.test); V1=$(g v1); S1=$(g s1); S2=$(g s2)
como() { local u=$1; shift; sql -tA -c "set role authenticated" -c "set prueba.uid='$u'" -c "$*" 2>&1; }
P=$(como "$EVA" "select public.crear_viaje_rutas('{\"sitio_id\":$S1,\"vehiculo_id\":$V1}')->>'id'")
O=$(mktemp -d)
for i in $(seq 20); do u=$EVA; [ $((i % 2)) = 0 ] && u=$EMI
  como "$u" "select 'gana', public.cambiar_viaje_rutas('{\"id\":$P,\"version\":1,\"que\":\"$i\"}') is not null" > "$O/$i" & done; wait
[ "$(cat "$O"/* | grep -c gana)" = 1 ] && [ "$(cat "$O"/* | grep -c CAMBIADO_POR_OTRO)" = 19 ] || { echo "FALLA: dos encargados a la vez"; cat "$O"/*; exit 1; }
echo "bien: 20 cambios a la vez, gana uno y 19 reciben el aviso"
# La misma pulsación 20 veces a la vez: un solo viaje.
for i in $(seq 20); do como "$EVA" "select public.crear_viaje_rutas('{\"sitio_id\":$S2,\"vehiculo_id\":$V1,\"clave\":\"00000000-0000-0000-0000-0000000000aa\"}')->>'id'" > "$O/$i" & done; wait
[ "$(cat "$O"/* | sort -u | wc -l)" = 1 ] || { echo "FALLA: viaje repetido"; cat "$O"/*; exit 1; }
echo "bien: 20 envíos iguales a la vez, un solo viaje"
# Mover viajes en sentidos contrarios entre dos furgonetas no se bloquea.
VB=$(g v2)
for i in $(seq 20); do a=$V1; b=$VB; [ $((i % 2)) = 0 ] && { a=$VB; b=$V1; }
  ( Q=$(como "$EVA" "select public.crear_viaje_rutas('{\"sitio_id\":$S1,\"vehiculo_id\":$a,\"hora\":\"09:00\"}')->>'id'")
    como "$EMI" "select public.cambiar_viaje_rutas('{\"id\":$Q,\"version\":1,\"vehiculo_id\":$b}')->>'vehiculo_id'" > "$O/$i" ) & done; wait
grep -L -x -e "$V1" -e "$VB" "$O"/* | grep . && { echo "FALLA: cruce de furgonetas"; cat "$O"/*; exit 1; }
echo "bien: 20 cruces a la vez entre dos furgonetas, sin bloqueos"
rep=$(sql -tA -c "select count(*) from (select 1 from rutas.paradas_rutas where estado='programada' and negocio_id<>(prueba.g('C'))::int group by vehiculo_id, fecha, orden having count(*)>1) x")
[ "$rep" = 0 ] || { echo "FALLA: dos viajes con el mismo orden ($rep)"; exit 1; }
echo "bien: ningún viaje comparte puesto"
echo "TODO BIEN: $(( $(grep -c '^bien' "/tmp/$BD.txt") + 4 )) comprobaciones"
