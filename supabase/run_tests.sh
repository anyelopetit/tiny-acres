#!/bin/sh
# Levanta un Postgres temporal con las migraciones y un doble local de Supabase, y ejecuta la orden dada.
#   supabase/run_tests.sh                            pruebas del servidor
#   supabase/run_tests.sh "$G" --script tests/friends.gd   dos jugadores en Godot
# Necesita postgres (initdb, pg_ctl, psql) y deno. No usa la red ni un proyecto real.
set -eu
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
db=$(mktemp -d /tmp/tiny-acres-db.XXXXXX)
server=
stop() {
  [ -z "$server" ] || kill "$server" 2>/dev/null || true
  pg_ctl -D "$db" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$db"
}
trap stop EXIT INT TERM
initdb -D "$db" -U postgres --auth=trust --locale=C --encoding=UTF8 >/dev/null
pg_ctl -D "$db" -o "-p 54329 -k $db -c listen_addresses=127.0.0.1" -l "$db/log" -w start >/dev/null
run() { psql -h 127.0.0.1 -p 54329 -U postgres -q -v ON_ERROR_STOP=1 "$@"; }
# Lo que Supabase ya trae y usan las migraciones.
run <<'SQL'
create role anon; create role authenticated;
create schema auth; create schema realtime;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$ select (nullif(current_setting('request.jwt.claims', true), '')::jsonb->>'sub')::uuid $$;
create table realtime.messages(id bigint generated always as identity, topic text, extension text);
alter table realtime.messages enable row level security;
create function realtime.topic() returns text language sql stable as $$ select nullif(current_setting('realtime.topic', true), '') $$;
grant usage on schema auth, realtime to authenticated, anon;
grant select, insert on realtime.messages to authenticated, anon;
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
SQL
for f in "$here"/migrations/*.sql; do run -1 -f "$f"; done
if [ $# -eq 0 ]; then
  run -o /dev/null -f "$here/tests.sql"
  echo "PASS: servidor"
  exit
fi
deno run --allow-net=127.0.0.1 --allow-run=psql "$here/tests_server.ts" >"$db/server.log" 2>&1 &
server=$!
until grep -q listo "$db/server.log"; do kill -0 "$server" || { cat "$db/server.log"; exit 1; }; sleep 0.2; done
code=0
TINY_ACRES_URL=http://127.0.0.1:54331 "$@" || code=$?
grep -v listo "$db/server.log" || true
exit $code
