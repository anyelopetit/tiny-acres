-- Copias recuperables, códigos que caducan y borrado de la cuenta.
create table public.backups (
  id bigint generated always as identity primary key,
  player uuid not null references public.players(id) on delete cascade,
  state jsonb not null,
  look jsonb not null,
  saved_at timestamptz,
  at timestamptz not null default now()
);
create index on public.backups(player, id);
alter table public.backups enable row level security;
revoke all on public.backups from public, anon, authenticated;

-- players.previous deja de usarse. La columna se conserva para poder volver atrás.
insert into public.backups(player, state, look, saved_at) select id, previous, look, saved_at from public.players where previous is not null;

-- Aparta la finca actual. Quedan las cinco más recientes.
create function private.set_aside(p public.players) returns void language plpgsql security definer set search_path = '' as $$
begin
  if p.state is null then return; end if;
  insert into public.backups(player, state, look, saved_at) values (p.id, p.state, p.look, p.saved_at);
  delete from public.backups where player = p.id and id not in (select id from public.backups where player = p.id order by id desc limit 5);
end $$;

-- Igual que antes, pero aparta en backups. Repetir un envío cuya respuesta se perdió no crea otra copia.
create or replace function public.farm_push(p_base bigint, p_push text, p_state jsonb, p_look jsonb, p_force boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); p public.players; title text; other boolean;
begin
  if jsonb_typeof(p_state) is distinct from 'object' or octet_length(p_state::text) > 400000
    or jsonb_typeof(p_state->'seed') is distinct from 'number' or jsonb_typeof(p_state->'level') is distinct from 'number'
    or jsonb_typeof(p_state->'plots') is distinct from 'object' then raise exception 'finca_no_valida'; end if;
  if jsonb_typeof(p_look) is distinct from 'array' or jsonb_array_length(p_look) <> 12 then raise exception 'aspecto_no_valido'; end if;
  if char_length(coalesce(p_push, '')) not between 16 and 64 then raise exception 'envio_no_valido'; end if;
  select * into p from public.players where id = me for update;
  other := p.version <> p_base and p.push is distinct from p_push;
  if other and p_force is not true then
    return jsonb_build_object('status', 'conflict', 'version', p.version, 'state', p.state, 'look', p.look, 'saved', extract(epoch from p.saved_at)::bigint);
  end if;
  if other or p.state->'seed' is distinct from p_state->'seed' then perform private.set_aside(p); end if;
  title := left(btrim(coalesce(p_state->>'name', '')), 16);
  update public.players set
    state = p_state, look = p_look, level = (p_state->>'level')::int, name = case when title = '' then 'Granjero' else title end,
    push = p_push, version = version + 1, saved_at = now()
    where id = me returning version into p.version;
  return jsonb_build_object('status', 'ok', 'version', p.version);
end $$;

create function public.backup_list() returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', state->'name', 'level', state->'level', 'xp', state->'xp', 'coins', state->'coins',
    'saved', extract(epoch from saved_at)::bigint) order by id desc) from public.backups where player = me), '[]'::jsonb);
end $$;

-- Cambia la finca actual por una copia y aparta la actual. Los saldos nunca se suman.
-- Si la respuesta se pierde, repetirlo da conflicto y farm_pull entrega la finca ya recuperada.
create function public.backup_restore(p_id bigint, p_base bigint) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); p public.players; b public.backups;
begin
  select * into p from public.players where id = me for update;
  if p.version <> p_base then return jsonb_build_object('status', 'conflict', 'version', p.version, 'state', p.state, 'look', p.look, 'saved', extract(epoch from p.saved_at)::bigint); end if;
  delete from public.backups where id = p_id and player = me returning * into b;
  if b.id is null then return jsonb_build_object('status', 'no_existe'); end if;
  perform private.set_aside(p);
  update public.players set state = b.state, look = b.look, level = (b.state->>'level')::int,
    name = coalesce(nullif(left(btrim(coalesce(b.state->>'name', '')), 16), ''), 'Granjero'),
    push = null, version = version + 1, saved_at = now()
    where id = me returning * into p;
  return jsonb_build_object('status', 'ok', 'version', p.version, 'state', p.state, 'look', p.look, 'saved', extract(epoch from p.saved_at)::bigint);
end $$;

-- El código para otro teléfono sirve 15 minutos. Los que ya estaban pedidos dejan de valer.
alter table public.players add column link_until timestamptz;

create or replace function public.link_code() returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); fresh text := private.random_code(12);
begin
  update public.players set link = private.hash(fresh), link_until = now() + interval '15 minutes' where id = me;
  return fresh;
end $$;

create or replace function public.device_link(p_code text) returns text language plpgsql security definer set search_path = '' as $$
declare found_player uuid;
begin
  if auth.uid() is null then raise exception 'sin_sesion'; end if;
  if private.whoami() is not null then return 'ya_enlazado'; end if;
  update public.players set link = null, link_until = null where link = private.hash(p_code) and link_until > now() returning id into found_player;
  if found_player is null then return 'no_existe'; end if;
  insert into public.devices(auth_id, player) values (auth.uid(), found_player);
  return 'enlazado';
end $$;

-- Borra la finca, las copias, los amigos, los riegos y el acceso de todos sus teléfonos. No se puede deshacer.
create function public.account_delete() returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.whoami(); ids uuid[];
begin
  if auth.uid() is null then raise exception 'sin_sesion'; end if;
  perform 1 from public.players where id = me for update;
  select array_agg(auth_id) into ids from public.devices where player = me;
  delete from public.players where id = me;
  delete from auth.users where id = any(coalesce(ids, '{}') || auth.uid());
  return 'borrada';
end $$;

revoke execute on function private.set_aside(public.players) from public;
revoke execute on function public.backup_list(), public.backup_restore(bigint, bigint), public.account_delete() from public, anon;
grant execute on function public.backup_list(), public.backup_restore(bigint, bigint), public.account_delete() to authenticated;
