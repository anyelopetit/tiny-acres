-- Tiny Acres en línea: copia de la finca, amigos por código, visitas y riego.
-- La app no lee ni escribe tablas. Todo pasa por funciones que comprueban quién llama.
create schema if not exists private;

create table public.players (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null default 'Granjero' check (char_length(name) between 1 and 16),
  look jsonb not null default '[]',
  level int not null default 0 check (level between 0 and 10),
  state jsonb,
  version bigint not null default 0,
  push text,
  previous jsonb,
  link text unique,
  saved_at timestamptz,
  seen_at timestamptz not null default now()
);
-- Un jugador puede entrar desde varios teléfonos.
create table public.devices (
  auth_id uuid primary key references auth.users(id) on delete cascade,
  player uuid not null references public.players(id) on delete cascade
);
create index on public.devices(player);
create table public.friendships (
  low uuid not null references public.players(id) on delete cascade,
  high uuid not null references public.players(id) on delete cascade,
  asked_by uuid not null,
  accepted boolean not null default false,
  primary key (low, high), check (low < high)
);
create index on public.friendships(high);
create table public.blocks (
  player uuid not null references public.players(id) on delete cascade,
  target uuid not null references public.players(id) on delete cascade,
  primary key (player, target)
);
create table public.helps (
  id bigint generated always as identity primary key,
  helper uuid not null references public.players(id) on delete cascade,
  owner uuid not null references public.players(id) on delete cascade,
  cell text not null,
  at timestamptz not null default now(),
  seen boolean not null default false
);
create index on public.helps(owner) where not seen;
create index on public.helps(helper, owner, at);

alter table public.players enable row level security;
alter table public.devices enable row level security;
alter table public.friendships enable row level security;
alter table public.blocks enable row level security;
alter table public.helps enable row level security;
revoke all on public.players, public.devices, public.friendships, public.blocks, public.helps from public, anon, authenticated;

-- ---------- ayudas internas

-- Sin letras ni cifras que se confundan.
create function private.random_code(n int) returns text language sql volatile set search_path = '' as $$
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + get_byte(uuid_send(gen_random_uuid()), 0) % 31, 1), '') from generate_series(1, n)
$$;

create function private.hash(p_code text) returns text language sql immutable set search_path = '' as $$
  select encode(sha256(convert_to(upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g')), 'UTF8')), 'hex')
$$;

create function private.whoami() returns uuid language sql stable security definer set search_path = '' as $$
  select player from public.devices where auth_id = auth.uid()
$$;

-- Jugador de quien llama. Lo crea la primera vez.
create function private.player() returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := private.whoami();
begin
  if auth.uid() is null then raise exception 'sin_sesion'; end if;
  if me is null then
    perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
    me := private.whoami();
    while me is null loop
      insert into public.players(code) values (private.random_code(8)) on conflict do nothing returning id into me;
    end loop;
    insert into public.devices(auth_id, player) values (auth.uid(), me) on conflict do nothing;
  end if;
  update public.players set seen_at = now() where id = me and seen_at < now() - interval '10 seconds';
  return me;
end $$;

create function private.blocked(a uuid, b uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where (player = a and target = b) or (player = b and target = a))
$$;

create function private.are_friends(a uuid, b uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.friendships where low = least(a, b) and high = greatest(a, b) and accepted) and not private.blocked(a, b)
$$;

-- Canal en directo de una finca: solo entran su dueño y sus amigos.
create function private.may_enter(p_topic text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.players p where p_topic = 'farm:' || p.id::text
    and (p.id = private.whoami() or private.are_friends(private.whoami(), p.id)))
$$;

-- ---------- finca

-- p_base es la última versión que este teléfono conoce. Si otro guardó después, no se pisa nada
-- salvo que el jugador lo pida con p_force. p_push identifica el envío: si la respuesta se
-- perdió, repetirlo no provoca un conflicto con uno mismo.
create function public.farm_push(p_base bigint, p_push text, p_state jsonb, p_look jsonb, p_force boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); p public.players; title text;
begin
  if jsonb_typeof(p_state) is distinct from 'object' or octet_length(p_state::text) > 400000
    or jsonb_typeof(p_state->'seed') is distinct from 'number' or jsonb_typeof(p_state->'level') is distinct from 'number'
    or jsonb_typeof(p_state->'plots') is distinct from 'object' then raise exception 'finca_no_valida'; end if;
  if jsonb_typeof(p_look) is distinct from 'array' or jsonb_array_length(p_look) <> 12 then raise exception 'aspecto_no_valido'; end if;
  if char_length(coalesce(p_push, '')) not between 16 and 64 then raise exception 'envio_no_valido'; end if;
  select * into p from public.players where id = me for update;
  if not p_force and p.version <> p_base and p.push is distinct from p_push then
    return jsonb_build_object('status', 'conflict', 'version', p.version, 'state', p.state, 'look', p.look, 'saved', extract(epoch from p.saved_at)::bigint);
  end if;
  title := left(btrim(coalesce(p_state->>'name', '')), 16);
  update public.players set
    previous = case when p_force or state->'seed' is distinct from p_state->'seed' then coalesce(state, previous) else previous end,
    state = p_state, look = p_look, level = (p_state->>'level')::int, name = case when title = '' then 'Granjero' else title end,
    push = p_push, version = version + 1, saved_at = now()
    where id = me returning version into p.version;
  return jsonb_build_object('status', 'ok', 'version', p.version);
end $$;

-- Devuelve la copia solo si hay una versión que este teléfono no conoce.
create function public.farm_pull(p_base bigint) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  return coalesce((select jsonb_build_object('version', version, 'push', push, 'state', state, 'look', look, 'saved', extract(epoch from saved_at)::bigint)
    from public.players where id = me and version <> p_base and state is not null), '{}'::jsonb);
end $$;

-- Código de un solo uso para abrir la finca en otro teléfono. Pedir uno nuevo anula el anterior.
create function public.link_code() returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); fresh text := private.random_code(12);
begin
  update public.players set link = private.hash(fresh) where id = me;
  return fresh;
end $$;

create function public.device_link(p_code text) returns text language plpgsql security definer set search_path = '' as $$
declare found_player uuid;
begin
  if auth.uid() is null then raise exception 'sin_sesion'; end if;
  if private.whoami() is not null then return 'ya_enlazado'; end if;
  update public.players set link = null where link = private.hash(p_code) returning id into found_player;
  if found_player is null then return 'no_existe'; end if;
  insert into public.devices(auth_id, player) values (auth.uid(), found_player);
  return 'enlazado';
end $$;

-- ---------- amigos

create function public.friend_list() returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  return jsonb_build_object(
    'id', me, 'code', (select code from public.players where id = me),
    'friends', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'level', p.level,
        'online', f.accepted and p.seen_at > now() - interval '75 seconds',
        'state', case when f.accepted then 'friend' when f.asked_by = me then 'sent' else 'received' end) order by f.accepted, p.name)
      from public.friendships f join public.players p on p.id = case when f.low = me then f.high else f.low end
      where me in (f.low, f.high) and not private.blocked(me, p.id)), '[]'::jsonb),
    'helps', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'cell', h.cell, 'at', extract(epoch from h.at)::bigint, 'name', p.name) order by h.id)
      from public.helps h join public.players p on p.id = h.helper where h.owner = me and not h.seen), '[]'::jsonb));
end $$;

create function public.friend_ask(p_code text) returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); other uuid; f public.friendships;
begin
  select id into other from public.players where code = upper(btrim(p_code));
  if other is null or private.blocked(me, other) then return 'no_existe'; end if;
  if other = me then return 'eres_tu'; end if;
  select * into f from public.friendships where low = least(me, other) and high = greatest(me, other) for update;
  if found then
    if f.accepted then return 'ya_amigos'; end if;
    if f.asked_by = me then return 'enviada'; end if;
    update public.friendships set accepted = true where low = f.low and high = f.high;
    return 'aceptada';
  end if;
  if (select count(*) from public.friendships where me in (low, high)) >= 100 or (select count(*) from public.friendships where asked_by = me and not accepted) >= 20 then return 'demasiadas'; end if;
  insert into public.friendships(low, high, asked_by) values (least(me, other), greatest(me, other), me) on conflict do nothing;
  return 'enviada';
end $$;

create function public.friend_answer(p_id uuid, p_accept boolean) returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  if p_accept then
    update public.friendships set accepted = true where low = least(me, p_id) and high = greatest(me, p_id) and asked_by = p_id;
    return case when found then 'aceptada' else 'no_existe' end;
  end if;
  delete from public.friendships where low = least(me, p_id) and high = greatest(me, p_id);
  return 'eliminada';
end $$;

create function public.friend_block(p_id uuid) returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  if not exists (select 1 from public.friendships where low = least(me, p_id) and high = greatest(me, p_id)) then return 'no_existe'; end if;
  insert into public.blocks(player, target) values (me, p_id) on conflict do nothing;
  delete from public.friendships where low = least(me, p_id) and high = greatest(me, p_id);
  return 'bloqueado';
end $$;

-- ---------- visitas

create function private.helps_left(me uuid, other uuid) returns int language sql stable security definer set search_path = '' as $$
  select greatest(0, 5 - count(*)::int) from public.helps where helper = me and owner = other and at >= date_trunc('day', now() at time zone 'utc') at time zone 'utc'
$$;

-- Solo sale lo que se ve al pasear. El oro, la mochila y las semillas son privados.
create function public.farm_visit(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  if not private.are_friends(me, p_id) then return jsonb_build_object('status', 'no_sois_amigos'); end if;
  return (select case when state is null then jsonb_build_object('status', 'sin_finca') else jsonb_build_object('status', 'ok', 'name', name, 'look', look, 'level', level,
    'farm', (select jsonb_object_agg(k, state->k) from unnest(array['seed','house','work','sectors','removed','plots','placed']) k),
    'left', private.helps_left(me, p_id),
    'helps', coalesce((select jsonb_agg(jsonb_build_object('cell', cell, 'at', extract(epoch from at)::bigint)) from public.helps where owner = p_id and not seen), '[]'::jsonb)) end
    from public.players where id = p_id);
end $$;

create function public.farm_help(p_id uuid, p_cell text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); plot jsonb; n int;
begin
  if not private.are_friends(me, p_id) then return jsonb_build_object('status', 'no_sois_amigos', 'left', 0); end if;
  -- El bloqueo de la fila evita dos riegos a la vez de la misma planta.
  select state->'plots'->p_cell into plot from public.players where id = p_id for update;
  n := private.helps_left(me, p_id);
  if n = 0 then return jsonb_build_object('status', 'ya_ayudaste', 'left', 0); end if;
  if plot is null or coalesce(plot->>'crop', '') = '' or (plot->>'watered_at')::bigint >= 0
    or exists (select 1 from public.helps where owner = p_id and cell = p_cell and not seen) then return jsonb_build_object('status', 'no_necesita', 'left', n); end if;
  insert into public.helps(helper, owner, cell) values (me, p_id, p_cell);
  return jsonb_build_object('status', 'gracias', 'left', n - 1);
end $$;

create function public.helps_seen(p_ids bigint[]) returns int language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player(); n int;
begin
  update public.helps set seen = true where owner = me and id = any(p_ids) and not seen;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- permisos

revoke all on schema private from public;
revoke execute on all functions in schema private from public;
grant usage on schema private to authenticated;
grant execute on function private.may_enter(text) to authenticated;
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace
    and p.proname in ('farm_push','farm_pull','link_code','device_link','friend_list','friend_ask','friend_answer','friend_block','farm_visit','farm_help','helps_seen') loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

create policy "entrar en la finca" on realtime.messages for select to authenticated
  using (realtime.messages.extension = 'broadcast' and private.may_enter((select realtime.topic())));
create policy "moverse por la finca" on realtime.messages for insert to authenticated
  with check (realtime.messages.extension = 'broadcast' and private.may_enter((select realtime.topic())));
