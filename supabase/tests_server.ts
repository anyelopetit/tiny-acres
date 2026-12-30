// Doble local de Supabase para las pruebas: cuentas anónimas, RPC y canales en directo.
// Las reglas son las de verdad: cada llamada y cada entrada a un canal se resuelve en Postgres
// con el rol authenticated y las migraciones de este directorio.
const PORT = 54331
const people = new Map<string, {id: string, until: number}>(), refresh = new Map<string, string>()

async function sql(q: string) {
  const out = await new Deno.Command('psql', {args: ['-h', '127.0.0.1', '-p', '54329', '-U', 'postgres', '-Atq', '-v', 'ON_ERROR_STOP=1', '-c', q]}).output()
  if (!out.success) throw Error(new TextDecoder().decode(out.stderr))
  return new TextDecoder().decode(out.stdout).trim()
}
const lit = (v: string) => "'" + v.replaceAll("'", "''") + "'"
const as = (uid: string) => `set local role authenticated; set local request.jwt.claims=${lit(JSON.stringify({sub: uid, role: 'authenticated'}))};`
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), {status, headers: {'Content-Type': 'application/json'}})

function session(id: string) {
  const access = crypto.randomUUID(), again = crypto.randomUUID()
  people.set(access, {id, until: Date.now() + 3600e3})
  refresh.set(again, id)
  return {access_token: access, refresh_token: again, expires_in: 3600, token_type: 'bearer'}
}
const who = (token?: string) => { const p = people.get(token ?? ''); return p && p.until > Date.now() ? p.id : null }

const rooms = new Map<string, Set<{ws: WebSocket, join: string}>>()
async function enter(topic: string, uid: string | null) {
  if (!uid) return false
  try {
    await sql(`begin; ${as(uid)} set local realtime.topic=${lit(topic)}; insert into realtime.messages(topic,extension) values (${lit(topic)},'broadcast'); rollback`)
    // La lectura se comprueba igual que en el servicio real: la fila tiene que ser visible.
    return await sql(`begin; insert into realtime.messages(topic,extension) values (${lit(topic)},'broadcast'); ${as(uid)} set local realtime.topic=${lit(topic)}; select count(*)>0 from realtime.messages; rollback`) === 't'
  } catch { return false }
}

function live(req: Request) {
  const {socket: ws, response} = Deno.upgradeWebSocket(req)
  const mine = new Map<string, {ws: WebSocket, join: string}>()
  const send = (to: {ws: WebSocket}, m: unknown) => { if (to.ws.readyState === 1) to.ws.send(JSON.stringify(m)) }
  ws.onmessage = async ({data}) => {
    const m = JSON.parse(data)
    if (m.event === 'heartbeat') return send({ws}, {topic: 'phoenix', event: 'phx_reply', payload: {status: 'ok', response: {}}, ref: m.ref})
    if (m.event === 'phx_join') {
      const ok = m.payload.config.private && m.topic.startsWith('realtime:') && await enter(m.topic.slice(9), who(m.payload.access_token))
      if (ok) {
        const seat = {ws, join: m.ref}
        mine.set(m.topic, seat)
        rooms.set(m.topic, (rooms.get(m.topic) ?? new Set()).add(seat))
      }
      return send({ws}, {topic: m.topic, event: 'phx_reply', payload: ok ? {status: 'ok', response: {postgres_changes: []}} : {status: 'error', response: {reason: 'Unauthorized'}}, ref: m.ref})
    }
    if (m.event === 'broadcast' && mine.has(m.topic)) for (const seat of rooms.get(m.topic)!) if (seat.ws !== ws) send(seat, {topic: m.topic, event: 'broadcast', payload: m.payload, ref: null})
  }
  ws.onclose = () => { for (const [t, seat] of mine) rooms.get(t)?.delete(seat) }
  return response
}

Deno.serve({hostname: '127.0.0.1', port: PORT, onListen: () => console.log('Supabase de prueba listo')}, async req => {
  const url = new URL(req.url)
  if (url.pathname === '/realtime/v1/websocket') return live(req)
  if (req.method !== 'POST') return reply(404, {})
  if (!req.headers.get('apikey')) return reply(401, {})
  const body = await req.json()
  if (url.pathname === '/auth/v1/signup') {
    const id = crypto.randomUUID()
    await sql(`insert into auth.users(id) values (${lit(id)})`)
    return reply(200, session(id))
  }
  if (url.pathname === '/auth/v1/token') {
    const id = refresh.get(body.refresh_token)
    if (!id) return reply(400, {error: 'invalid_grant'})
    refresh.delete(body.refresh_token)
    return reply(200, session(id))
  }
  const name = /^\/rest\/v1\/rpc\/([a-z_]+)$/.exec(url.pathname)?.[1]
  if (!name) return reply(404, {})
  const uid = who(req.headers.get('authorization')?.slice(7))
  if (!uid) return reply(401, {message: 'JWT expired'})
  try {
    const types = JSON.parse(await sql(`select coalesce(json_object_agg(n, t::regtype::text) filter (where n is not null), '{}') from pg_proc p left join lateral unnest(p.proargnames, p.proargtypes::oid[]) a(n,t) on true where p.pronamespace='public'::regnamespace and proname=${lit(name)}`))
    const args = Object.entries(body).map(([k, v]) => {
      if (!types[k]) throw Error('argumento ' + k)
      const value = Array.isArray(v) && types[k].endsWith('[]') ? '{' + v.join(',') + '}' : typeof v === 'string' && types[k] !== 'jsonb' ? v : JSON.stringify(v)
      return `${k} => ${lit(value)}::${types[k]}`
    })
    return reply(200, JSON.parse(await sql(`begin; ${as(uid)} select coalesce(to_json(public.${name}(${args.join(',')})),'null'); commit`)))
  } catch (e) {
    console.error(name, (e as Error).message)
    return reply(400, {message: 'error'})
  }
})
