-- Reglas del servidor con tres jugadores: Ana (a), Beto (b) y Carla (c).
create temp table t(k text primary key, v text);
grant all on t to authenticated;
insert into auth.users values ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b'), ('00000000-0000-0000-0000-00000000000c'), ('00000000-0000-0000-0000-00000000000d');
create function pg_temp.be(who text) returns void language sql as $$ select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000' || who || '"}', false) $$;
create function pg_temp.eq(got text, want text, what text) returns void language plpgsql as $$ begin if got is distinct from want then raise exception 'FALLA %: % en vez de %', what, got, want; end if; end $$;
create function pg_temp.farm(seed int, level int) returns jsonb language sql as $$ select jsonb_build_object('seed', seed, 'level', level, 'name', 'Finca ' || seed, 'coins', 999, 'items', '{"radish":3}'::jsonb, 'seeds', '{}'::jsonb,
  'house', 0, 'work', '{}'::jsonb, 'sectors', '["3,3"]'::jsonb, 'removed', '{}'::jsonb, 'placed', '{}'::jsonb,
  'plots', '{"30,33":{"crop":"radish","watered_at":-1},"31,30":{"crop":"radish","watered_at":-1},"32,33":{"crop":"radish","watered_at":50},"33,33":{"crop":"","watered_at":-1}}'::jsonb) $$;
create function pg_temp.look() returns jsonb language sql as $$ select '[0,0,0,0,0,0,0,1,0,0,0,0]'::jsonb $$;
create function pg_temp.enters(topic text) returns text language plpgsql as $$ begin
  perform set_config('realtime.topic', topic, false);
  insert into realtime.messages(topic, extension) values (topic, 'broadcast');
  return 'sí'; exception when insufficient_privilege then return 'no'; end $$;
set role authenticated;

-- Copia en la nube
select pg_temp.be('a');
insert into t select 'a', friend_list()->>'id';
insert into t select 'ca', friend_list()->>'code';
select pg_temp.eq(farm_push(0, 'envio-aaaaaaaaaaaa1', pg_temp.farm(1, 2), pg_temp.look())->>'version', '1', 'primera copia');
select pg_temp.eq(farm_push(0, 'envio-aaaaaaaaaaaa1', pg_temp.farm(1, 2), pg_temp.look())->>'status', 'ok', 'reintento tras perder la respuesta');
select pg_temp.eq(farm_push(0, 'envio-aaaaaaaaaaaa2', pg_temp.farm(1, 3), pg_temp.look())->>'status', 'conflict', 'base antigua');
select pg_temp.eq(farm_push(2, 'envio-aaaaaaaaaaaa3', pg_temp.farm(9, 0), pg_temp.look())->>'version', '3', 'partida nueva');
select pg_temp.eq(farm_pull(3)::text, '{}', 'sin novedades');
do $$ begin perform farm_push(3, 'envio-aaaaaaaaaaaa5', pg_temp.farm(9, 100), pg_temp.look()); raise 'FALLA: nivel 100 aceptado'; exception when check_violation then null; end $$;
select pg_temp.eq(farm_pull(2)->'state'->>'seed', '9', 'hay una versión nueva');
reset role;
select pg_temp.eq((select string_agg(state->>'seed', ',') from backups), '1', 'la finca anterior se conserva');
set role authenticated;
do $$ begin perform farm_push(3, 'envio-aaaaaaaaaaaa4', '[]', pg_temp.look()); raise 'FALLA: finca no válida aceptada'; exception when raise_exception then if sqlerrm <> 'finca_no_valida' then raise; end if; end $$;
do $$ begin perform 1 from players; raise 'FALLA: tabla legible'; exception when insufficient_privilege then null; end $$;

-- Otro teléfono de Ana
insert into t select 'link', link_code();
select pg_temp.be('d');
select pg_temp.eq(device_link('ZZZZZZZZZZZZ'), 'no_existe', 'código inventado');
select pg_temp.eq(device_link((select lower(left(v, 6)) || ' ' || substr(v, 7) from t where k = 'link')), 'enlazado', 'otro teléfono');
select pg_temp.eq(friend_list()->>'id', (select v from t where k = 'a'), 'mismo jugador');
select pg_temp.be('c');
select pg_temp.eq(device_link((select v from t where k = 'link')), 'no_existe', 'el código sirve una vez');

-- Amigos
select pg_temp.be('b');
insert into t select 'b', friend_list()->>'id';
select pg_temp.eq(farm_visit((select v from t where k = 'a')::uuid)->>'status', 'no_sois_amigos', 'visita sin amistad');
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '30,33')->>'status', 'no_sois_amigos', 'riego sin amistad');
select pg_temp.eq(pg_temp.enters('farm:' || (select v from t where k = 'a')), 'no', 'canal sin amistad');
select pg_temp.eq(pg_temp.enters('farm:' || (select v from t where k = 'b')), 'sí', 'canal propio');
select pg_temp.eq(friend_ask((select v from t where k = 'ca')), 'enviada', 'solicitud');
select pg_temp.eq(friend_answer((select v from t where k = 'a')::uuid, true), 'no_existe', 'nadie acepta su propia solicitud');
select pg_temp.eq(farm_visit((select v from t where k = 'a')::uuid)->>'status', 'no_sois_amigos', 'visita sin aceptar');
select pg_temp.be('a');
select pg_temp.eq(jsonb_typeof(friend_list()->'friends'->0->'look'), 'null', 'retrato privado antes de aceptar');
select pg_temp.eq(friend_list()->'friends'->0->>'state', 'received', 'solicitud recibida');
select pg_temp.eq(friend_answer((select v from t where k = 'b')::uuid, true), 'aceptada', 'aceptar');

-- Visita y riego
select pg_temp.be('b');
select pg_temp.eq((friend_list()->'friends'->0->'look' = pg_temp.look())::text, 'true', 'retrato aceptado');
select pg_temp.eq(farm_visit((select v from t where k = 'a')::uuid)->'farm'->>'seed', '9', 'visita');
select pg_temp.eq((farm_visit((select v from t where k = 'a')::uuid)->'farm' ?| array['coins','items','seeds','stats','orders'])::text, 'false', 'el inventario es privado');
select pg_temp.eq(pg_temp.enters('farm:' || (select v from t where k = 'a')), 'sí', 'canal de una amiga');
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '30,33')->>'status', 'gracias', 'riego');
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '30,33')->>'status', 'no_necesita', 'ya regada');
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '32,33')->>'status', 'no_necesita', 'creciendo');
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '33,33')->>'status', 'no_necesita', 'sin sembrar');
reset role;
insert into helps(helper, owner, cell, seen) select (select v from t where k = 'b')::uuid, (select v from t where k = 'a')::uuid, 'x', true from generate_series(1, 4);
set role authenticated;
select pg_temp.eq(farm_help((select v from t where k = 'a')::uuid, '31,30')->>'status', 'ya_ayudaste', 'cinco riegos al día');
select pg_temp.eq(farm_push(0, 'envio-bbbbbbbbbbbb1', pg_temp.farm(5, 11), pg_temp.look())->>'status', 'ok', 'finca de nivel 11');
select pg_temp.be('a');
select pg_temp.eq(farm_visit((select v from t where k = 'b')::uuid)->>'level', '11', 'visita a una finca de nivel 11');
select pg_temp.eq(friend_list()->'helps'->0->>'cell', '30,33', 'aviso del riego');
select pg_temp.eq(helps_seen(array[(friend_list()->'helps'->0->>'id')::bigint])::text, '1', 'aviso visto');
select pg_temp.eq(friend_list()->>'helps', '[]', 'aviso una sola vez');

-- Bloqueo
select pg_temp.eq(friend_block((select v from t where k = 'b')::uuid), 'bloqueado', 'bloquear');
select pg_temp.be('b');
select pg_temp.eq(friend_ask((select v from t where k = 'ca')), 'no_existe', 'el bloqueado no la encuentra');
select pg_temp.eq(pg_temp.enters('farm:' || (select v from t where k = 'a')), 'no', 'canal tras el bloqueo');

-- Copias: Eva (e) tiene dos conflictos seguidos y recupera la primera
reset role;
insert into auth.users select ('00000000-0000-0000-0000-00000000000' || c)::uuid from unnest(array['e', 'f', '1']) c;
create function pg_temp.coins(n int) returns jsonb language sql as $$ select pg_temp.farm(5, 1) || jsonb_build_object('coins', n) $$;
create function pg_temp.kept() returns text language sql as $$ select coalesce(string_agg(b->>'coins', ',' order by n), '') from jsonb_array_elements(backup_list()) with ordinality x(b, n) $$;
set role authenticated;
select pg_temp.be('e');
select farm_push(0, 'envio-eeeeeeeeeeee1', pg_temp.coins(100), pg_temp.look());
select farm_push(1, 'envio-eeeeeeeeeeee2', pg_temp.coins(110), pg_temp.look());
select pg_temp.eq(pg_temp.kept(), '', 'guardar normalmente no crea copias');
select farm_push(1, 'envio-eeeeeeeeeeee3', pg_temp.coins(200), pg_temp.look(), true);
select farm_push(1, 'envio-eeeeeeeeeeee3', pg_temp.coins(200), pg_temp.look(), true);
select pg_temp.eq(pg_temp.kept(), '110', 'repetir el envío no crea otra copia');
select farm_push(1, 'envio-eeeeeeeeeeee4', pg_temp.coins(300), pg_temp.look(), true);
select pg_temp.eq(pg_temp.kept(), '200,110', 'dos conflictos, dos copias');
insert into t select 'copia', backup_list()->1->>'id';
select pg_temp.be('f');
select pg_temp.eq(backup_list()::text, '[]', 'otra cuenta no ve las copias');
select pg_temp.eq(backup_restore((select v from t where k = 'copia')::bigint, 0)->>'status', 'no_existe', 'otra cuenta no las recupera');
select pg_temp.be('e');
select pg_temp.eq(backup_restore((select v from t where k = 'copia')::bigint, 4)->>'status', 'conflict', 'recuperar sin estar al día');
select pg_temp.eq(pg_temp.kept(), '200,110', 'el conflicto no toca las copias');
select pg_temp.eq(backup_restore((select v from t where k = 'copia')::bigint, 5)->'state'->>'coins', '110', 'recuperar la primera');
select pg_temp.eq(pg_temp.kept(), '300,200', 'la actual se aparta');
select pg_temp.eq(farm_pull(5)->'state'->>'coins', '110', 'el otro teléfono la recibe');
select pg_temp.eq(farm_push(6, 'envio-eeeeeeeeeeee5', pg_temp.coins(120), pg_temp.look())->>'status', 'ok', 'se sigue jugando');
select farm_push(0, 'envio-eeeeeeeee-' || lpad(n::text, 4, '0'), pg_temp.coins(n), pg_temp.look(), true) from generate_series(1, 7) n;
select pg_temp.eq(pg_temp.kept(), '6,5,4,3,2', 'como mucho cinco');
do $$ begin perform 1 from backups; raise 'FALLA: copias legibles'; exception when insufficient_privilege then null; end $$;
do $$ begin perform private.set_aside(null); raise 'FALLA: función interna accesible'; exception when insufficient_privilege then null; end $$;

-- El código caduca
insert into t select 'tarde', link_code();
reset role; update players set link_until = now() - interval '1 second' where link is not null; set role authenticated;
select pg_temp.be('1');
select pg_temp.eq(device_link((select v from t where k = 'tarde')), 'no_existe', 'código caducado');
select pg_temp.be('e'); insert into t select 'pronto', link_code();
select pg_temp.be('1');
select pg_temp.eq(device_link((select v from t where k = 'pronto')), 'enlazado', 'código reciente');

-- Borrar la cuenta desde el segundo teléfono
select pg_temp.be('e'); insert into t select 'e', friend_list()->>'id';
select pg_temp.be('f'); insert into t select 'cf', friend_list()->>'code';
select pg_temp.be('e'); select friend_ask((select v from t where k = 'cf'));
select pg_temp.be('f'); select friend_answer((select v from t where k = 'e')::uuid, true);
select pg_temp.be('1');
select pg_temp.eq(account_delete(), 'borrada', 'borrar la cuenta');
reset role;
select pg_temp.eq((select count(*) from players where id = (select v from t where k = 'e')::uuid)::text, '0', 'sin finca');
select pg_temp.eq((select count(*) from backups where player = (select v from t where k = 'e')::uuid)::text, '0', 'sin copias');
select pg_temp.eq((select string_agg(right(id::text, 1), ',' order by id) from auth.users), 'a,b,c,d,f', 'solo se borran sus accesos');
set role authenticated;
select pg_temp.be('f');
select pg_temp.eq(friend_list()->>'friends', '[]', 'desaparece de los amigos');
select pg_temp.be('e');
do $$ begin perform friend_list(); raise 'FALLA: la cuenta borrada vuelve'; exception when foreign_key_violation then null; end $$;

-- Sin entrar no se puede nada
reset role; set role anon;
do $$ declare q text; begin foreach q in array array['backup_list()', 'backup_restore(1,1)', 'account_delete()', 'farm_push(0,null,null,null)', 'link_code()', 'device_link(null)'] loop
  begin execute 'select public.' || q; raise 'FALLA: anon puede %', q; exception when insufficient_privilege then null; end;
end loop; end $$;
