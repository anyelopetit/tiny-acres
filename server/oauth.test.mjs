import test from 'node:test'
import assert from 'node:assert/strict'
import {createHash,randomBytes} from 'node:crypto'
import {broker} from './oauth.mjs'

for(const provider of ['google','facebook']) test(provider+' login',async t=>{
  let now=1
  const app=broker({PUBLIC_ORIGIN:'https://example.org',GOOGLE_CLIENT_ID:'g',GOOGLE_CLIENT_SECRET:'test',
    FACEBOOK_APP_ID:'f',FACEBOOK_APP_SECRET:'test',FACEBOOK_GRAPH_VERSION:'v22.0'},async (url,opts)=>{
    if (opts.body) {
      assert.equal(opts.body.get('redirect_uri'),'https://example.org/callback/'+provider)
      return Response.json({access_token:'fixture'})
    }
    assert.equal(opts.headers.Authorization,'Bearer fixture')
    return Response.json(provider==='google'?{sub:'g-user'}:{id:'f-user'})
  },()=>now)
  await new Promise(r=>app.listen(0,'127.0.0.1',r))
  t.after(()=>app.close())
  const origin='http://127.0.0.1:'+app.address().port
  const verifier=randomBytes(32).toString('hex')
  const challenge=createHash('sha256').update(verifier).digest('hex')
  async function login(){
    const start=await fetch(origin+'/start/'+provider+'?challenge='+challenge,{redirect:'manual'})
    const state=new URL(start.headers.get('location')).searchParams.get('state')
    const cookie=start.headers.get('set-cookie').split(';')[0]
    const callback=origin+'/callback/'+provider+'?code=abc&state='+state
    assert.equal((await fetch(callback)).status,403)
    const result=await fetch(callback,{headers:{cookie}})
    assert.equal(result.status,200)
    assert.equal((await fetch(callback,{headers:{cookie}})).status,403)
    return (await result.text()).match(/\d{8}/)[0]
  }
  const redeem=(code,v=verifier)=>fetch(origin+'/redeem',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({verifier:v,code})})
  const code=await login()
  assert.equal((await redeem(code,'a'.repeat(64))).status,410)
  assert.equal((await redeem('00000000')).status,403)
  assert.match((await (await redeem(code)).json()).account,/^[a-f0-9]{64}$/)
  assert.equal((await redeem(code)).status,410)
  const expired=await login()
  now+=121000
  assert.equal((await redeem(expired)).status,410)
})
