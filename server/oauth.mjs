import {createServer} from 'node:http'
import {createHash,randomBytes,randomInt} from 'node:crypto'
import {pathToFileURL} from 'node:url'

const hash = s => createHash('sha256').update(s).digest('hex')
const random = () => randomBytes(32).toString('hex')
const hex = /^[a-f0-9]{64}$/
const form = data => new URLSearchParams(data)
const ttl = 300000

// Single-instance broker. Provider tokens live only for the profile request.
export function broker(env, request = fetch, clock = Date.now) {
  const base = new URL(env.PUBLIC_ORIGIN)
  if (base.protocol !== 'https:' || base.origin !== env.PUBLIC_ORIGIN) throw Error('PUBLIC_ORIGIN must be an HTTPS origin')
  const v = env.FACEBOOK_GRAPH_VERSION
  if (env.FACEBOOK_APP_ID && !/^v\d+\.\d+$/.test(v)) throw Error('Set FACEBOOK_GRAPH_VERSION')
  const providers = new Map([
    ['google', {id:env.GOOGLE_CLIENT_ID, secret:env.GOOGLE_CLIENT_SECRET,
      authorize:'https://accounts.google.com/o/oauth2/v2/auth', scope:'openid',
      token:'https://oauth2.googleapis.com/token', profile:'https://openidconnect.googleapis.com/v1/userinfo', key:'sub'}],
    ['facebook', {id:env.FACEBOOK_APP_ID, secret:env.FACEBOOK_APP_SECRET,
      authorize:'https://www.facebook.com/'+v+'/dialog/oauth', scope:'public_profile',
      token:'https://graph.facebook.com/'+v+'/oauth/access_token', profile:'https://graph.facebook.com/'+v+'/me?fields=id', key:'id'}]
  ])
  const flows = new Map(), pins = new Map()
  const json = async (url, options) => {
    const response = await request(url, {...options, redirect:'error', signal:AbortSignal.timeout(10000)})
    if (!response.ok) throw Error('Provider rejected request')
    return response.json()
  }
  return createServer(async (req,res) => {
    res.setHeader('Cache-Control','no-store')
    res.setHeader('Referrer-Policy','no-referrer')
    res.setHeader('Content-Security-Policy',"default-src 'none'; frame-ancestors 'none'; base-uri 'none'")
    res.setHeader('X-Content-Type-Options','nosniff')
    const end = (status, body='Vuelve a Tiny Acres e inténtalo otra vez.', type='text/plain') => {
      res.writeHead(status,{'Content-Type':type+'; charset=utf-8'})
      res.end(body)
    }
    try {
      for (const map of [flows,pins]) for (const [key,item] of map) if (item.until<=clock()) map.delete(key)
      const url = new URL(req.url,base)
      if (req.method==='POST' && url.pathname==='/redeem') {
        if (req.headers['content-type']!=='application/json') return end(415)
        let data=''
        for await (const part of req) {
          data+=part
          if (data.length>512) return end(413)
        }
        const {verifier,code} = JSON.parse(data)
        if (typeof verifier!=='string' || !hex.test(verifier)) return end(400)
        const key=hash(verifier), pin=pins.get(key)
        if (!pin || pin.until<=clock()) return end(410)
        if (pin.code!==code) {
          if (--pin.tries===0) pins.delete(key)
          return end(403)
        }
        pins.delete(key)
        return end(200, JSON.stringify({account:pin.account}),'application/json')
      }
      const match=/^\/(start|callback)\/(google|facebook)$/.exec(url.pathname)
      if (!match || req.method!=='GET') return end(404)
      const [,action,name]=match, p=providers.get(name)
      if (!p.id || !p.secret) return end(503,'Proveedor sin configurar. Vuelve al juego.')
      const redirect_uri=base.origin+'/callback/'+name
      const cookies='; Path=/; HttpOnly; Secure; SameSite=Lax'
      if (action==='start') {
        const challenge=url.searchParams.get('challenge')
        if (!hex.test(challenge)) return end(400)
        if (flows.size+pins.size>=2000) return end(429)
        const state=random(), browser=random()
        flows.set(state,{name,browser,challenge,until:clock()+ttl})
        res.setHeader('Set-Cookie','__Host-tiny='+browser+'; Max-Age=300'+cookies)
        res.writeHead(302,{Location:p.authorize+'?'+form({client_id:p.id,redirect_uri,response_type:'code',scope:p.scope,state})})
        return res.end()
      }
      const state=url.searchParams.get('state'), flow=flows.get(state)
      if (!flow || flow.name!==name || !req.headers.cookie?.split(/; */).includes('__Host-tiny='+flow.browser)) return end(403)
      flows.delete(state)
      res.setHeader('Set-Cookie','__Host-tiny=; Max-Age=0'+cookies)
      const code=url.searchParams.get('code')
      if (!code || url.searchParams.has('error')) return end(400,'Acceso cancelado. Vuelve al juego.')
      const token=await json(p.token,{method:'POST',body:form({client_id:p.id,client_secret:p.secret,code,redirect_uri,grant_type:'authorization_code'})})
      if (!token.access_token) return end(502)
      const profile=await json(p.profile,{headers:{Authorization:'Bearer '+token.access_token}})
      const subject=profile[p.key]
      if (typeof subject!=='string' || !subject) return end(502)
      const pin=String(randomInt(10000000,100000000))
      pins.set(flow.challenge,{account:hash(name+':'+subject),code:pin,tries:5,until:clock()+120000})
      end(200,'Tiny Acres · Tu código es '+pin+'. Vuelve al juego en menos de dos minutos. No compartas este código.')
    } catch { end(400) }
  })
}

if (import.meta.url===pathToFileURL(process.argv[1]).href) {
  broker(process.env).listen(Number(process.env.PORT||8080),process.env.HOST||'127.0.0.1')
}
