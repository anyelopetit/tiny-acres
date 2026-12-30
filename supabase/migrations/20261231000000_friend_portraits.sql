create or replace function public.friend_list() returns jsonb language plpgsql security definer set search_path = '' as $$
declare me uuid := private.player();
begin
  return jsonb_build_object(
    'id', me, 'code', (select code from public.players where id = me),
    'friends', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'level', p.level,
        'look', case when f.accepted then p.look else null end,
        'online', f.accepted and p.seen_at > now() - interval '75 seconds',
        'state', case when f.accepted then 'friend' when f.asked_by = me then 'sent' else 'received' end) order by f.accepted, p.name)
      from public.friendships f join public.players p on p.id = case when f.low = me then f.high else f.low end
      where me in (f.low, f.high) and not private.blocked(me, p.id)), '[]'::jsonb),
    'helps', coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'cell', h.cell, 'at', extract(epoch from h.at)::bigint, 'name', p.name) order by h.id)
      from public.helps h join public.players p on p.id = h.helper where h.owner = me and not h.seen), '[]'::jsonb));
end $$;
