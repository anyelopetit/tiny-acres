// Original pixel sprites. Run from the project root with Node 24.
// Los personajes salen de tools/granjero.py. generateCharacterSheets queda en art_sprites.mjs como referencia del diseño anterior.
import {mkdirSync,writeFileSync} from 'node:fs'
import {deflateSync,crc32} from 'node:zlib'
import {generateFarmDetails,generateAppIcon} from './art_sprites.mjs'
const ink='482639',gold='ffc445',white='fff2d5',leaf='76af34',green='287248',red='d84932',blue='3a90d2',wood='a85932'
let w,h,bytes,ox,oy
function canvas(width,height){
 w=width;h=height;ox=oy=0;bytes=Buffer.alloc((4*w+1)*h)
}
function box(x,y,a,b,c){
 const rgba=parseInt(c+'ff',16)
 for(let j=y+oy;j<y+oy+b;j++)for(let i=x+ox;i<x+ox+a;i++){
  if(i>=0&&j>=0&&i<w&&j<h)bytes.writeUInt32BE(rgba,j*(4*w+1)+1+4*i)
 }
}
function block(x,y,a,b,c){
 box(x,y,a,b,ink);box(x+1,y+1,a-2,b-2,c)
}
function disc(x,y,r,c){
 for(let i=-r;i<=r;i++){
  const d=Math.floor(Math.sqrt(r*r-i*i))
  box(x-d,y+i,2*d+1,1,c)
 }
}
function u32(i){let b=Buffer.alloc(4);b.writeUInt32BE(i);return b}
function chunk(type,data){
 const body=Buffer.concat([Buffer.from(type),data])
 return Buffer.concat([u32(data.length),body,u32(crc32(body))])
}
function saveBuffer(id, width, height, buf){
 const file='assets/'+id+'.png'
 mkdirSync(file.slice(0,file.lastIndexOf('/')),{recursive:true})
 writeFileSync(file,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
 chunk('IHDR',Buffer.concat([u32(width),u32(height),Buffer.from([8,6,0,0,0])])),
 chunk('IDAT',deflateSync(buf)),chunk('IEND',Buffer.alloc(0))]))
}
function save(id){
 saveBuffer(id,w,h,bytes)
}
generateFarmDetails(saveBuffer)
generateAppIcon(saveBuffer)

canvas(64*8,32*4)
for(let i=0;i<32;i++){
 ox=i%8*64;oy=(i>>3)*32
 for(let y=0;y<32;y++){
  const r=2+Math.min(y,31-y)*2
  box(32-r,y,2*r,1,['91bf50','b87844','7b492e','459cbe'][i>>3])
 }
 for(let j=0;j<7;j++)box(19+(i*7+j*11)%25,10+(j*7+i)%12,3,1,['afd65e','98502c','59351f','93dfe7'][i>>3])
}
save('terrain/ground')
canvas(64*8,96)
for(let i=0;i<8;i++){
 ox=i*64
 if(i<4){
  block(26,49,12,35,wood)
  for(const [x,y] of [[32,44],[19,48],[45,48],[32,29]]){
   disc(x,y,17,green);disc(x-1,y-3,14,[leaf,'57a743','b4ce4a','ed869e'][i])
   disc(x-5,y-8,7,i===3?'ffbbbd':'bbdc60')
  }
 }else if(i===4){
  disc(32,72,13,ink);disc(32,71,12,'838399');disc(28,68,8,'c1bfc2')
 }else if(i===5){
  block(10,63,45,18,wood);disc(16,72,8,gold)
 }else{
  for(const x of [20,30,40]){disc(x,74,8,green);disc(x,70,7,leaf);disc(x,68,3,i===6?white:gold)}
 }
}
save('vegetation/trees')
canvas(8*96,96)
for(let i=0;i<8;i++){
 ox=i*96
 block(14,43,68,43,i===2?red:'efad63')
 for(let y=0;y<34;y++){
  const r=8+y
  box(48-r,11+y,2*r,1,ink)
  box(50-r,11+y,2*r-4,1,[red,wood,'b4322a',blue,red,green,wood,red][i])
 }
 for(let y=46;y<84;y+=6)box(15,y,66,1,'d59253')
 block(38,59,20,27,wood);box(52,72,3,3,gold)
 for(let y=16;y<43;y+=6)box(60-y,y,2*y-24,1,'bd522c')
 for(const x of [20,61])block(x,55,14,16,'97e4ed')
 if(i===3)for(const s of [-1,1]){
  block(45,31+s*17,6,18,white);block(38+s*17,38,18,6,white)
 }
 if(i===4)block(66,8,10,24,wood)
 if(i===5)for(let j=0;j<7;j++)block(13+j*10,42,11,16,j%2?white:red)
}
save('buildings/modules')
canvas(32*16,32)
for(let i=0;i<16;i++){
 ox=i*32
 const c=[gold,blue,leaf,wood,'adaabb',white,white,gold,red,blue,green,wood,red,white,gold,blue][i]
 if(i===0||i===4||i===5){disc(16,16,12,ink);disc(16,16,10,c);disc(13,12,4,white)}
 else if(i===1||i===9){block(8,4,16,16,blue);block(5,11,22,17,blue);box(1,13,9,4,blue)}
 else if(i===2||i===8){block(6,4,20,24,'dda456');disc(16,16,6,c)}
 else if(i===3||i===11){block(13,5,6,24,wood);block(9,6,16,10,c)}
 else if(i===14){block(6,5,20,14,gold);block(13,18,6,8,gold);block(8,24,16,5,gold)}
 else if(i===10){disc(10,12,7,gold);disc(22,12,7,'efbc83');block(3,18,26,10,green)}
 else if(i===12){block(5,10,22,18,wood);for(let j=0;j<5;j++)box(3+j*5,6,5,8,j%2?white:red)}
 else{block(6,4,20,24,c);for(let y=10;y<24;y+=5)box(10,y,12,2,wood)}
}
save('ui/items')
// Short non-musical UI and farm noises, 22.05 kHz mono PCM.
mkdirSync('assets/audio',{recursive:true})
for(const [name,duration,hz] of [['tap',0.055,730],['hoe',0.13,125],['water',0.34,0]]){
 const n=Math.floor(22050*duration)
 const wav=Buffer.alloc(44+2*n)
 wav.write('RIFF');wav.writeUInt32LE(36+n*2,4);wav.write('WAVEfmt ',8)
 wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22)
 wav.writeUInt32LE(22050,24);wav.writeUInt32LE(44100,28)
 wav.writeUInt16LE(2,32);wav.writeUInt16LE(16,34)
 wav.write('data',36);wav.writeUInt32LE(2*n,40)
 let noise=17,last=0
 for(let i=0;i<n;i++){
  noise=(noise*16807)%2147483647
  last=.8*last+.2*(noise/1073741824-1)
  const v=hz?Math.sin(2*Math.PI*hz*i/22050)*.55+last:last
  wav.writeInt16LE(Math.round(12000*v*(1-i/n)**3),44+i*2)
 }
 writeFileSync('assets/audio/'+name+'.wav',wav)
}


// Editor and world share the same five 48 px cells.
canvas(240,48)
for(let i=0;i<5;i++){
 ox=48*i;oy=0
 if(i===0){
  for(const y of [18,27])block(2,y,44,7,'eeb65b')
  for(const x of [6,32]){block(x,9,9,31,wood);box(x+1,10,7,4,'ffd285');box(x+2,14,2,22,'e69847')}
 }else if(i===1){
  for(let y=0;y<22;y++){
   const r=22-2*Math.abs(y-11)
   box(24-r,13+y,2*r,1,y%4?'dda86b':'be804b')
  }
 }else if(i===2){
  for(let x=8;x<=40;x+=8){
   const y=17+x%13
   disc(x,31,7,green);disc(x,y,6,white);disc(x,y,3,gold)
  }
 }else{
  block(i===3?6:33,24,8,17,wood)
  block(1,11,46,9,'ec9256');block(0,24,48,8,'ffc46d')
 }
}
save('decorations/garden')

