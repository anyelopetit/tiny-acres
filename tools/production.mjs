// Pixel art for production markers. Run from the project root using Node 24.
import {writeFileSync,mkdirSync} from 'node:fs'
import {crc32,deflateSync} from 'node:zlib'
const w=192,h=64,stride=4*w+1,data=Buffer.alloc(h*stride)
const ink='482639',sun='ffc445',cream='fff2d5',red='d84932',wood='a85932',shade='803d2e',oak='dd8950',light='ffd087',sky='76dcff',green='287248',lime='92ca41'
let tile=0
function rect(x,y,a,b,c){
 if(x<0||y<0||x+a>32||y+b>32)throw Error([tile,x,y,a,b])
 for(let j=y;j<y+b;j++)for(let i=x;i<x+a;i++)
  data.writeUInt32BE(parseInt(c+'ff',16),(j+32*Math.floor(tile/6))*stride+1+4*(i+32*(tile%6)))
}
function rim(x,y,a,b,c){rect(x,y,a,b,ink);rect(x+1,y+1,a-2,b-2,c)}
function oval(x,y,a,b,c){
 for(let j=-b;j<=b;j++){const d=Math.floor(a*Math.sqrt(1-(j/b)**2));rect(x-d,y+j,2*d+1,1,c)}
}
function shine(x,y){rect(x-2,y,5,1,cream);rect(x,y-2,1,5,cream)}
function plank(x,y,w){rim(x,y,w,5,wood);rect(x+1,y+1,w-2,1,light);rect(x+2,y+2,1,1,ink);rect(x+w-3,y+2,1,1,ink)}
function egg(x,y){oval(x,y,5,7,ink);oval(x,y,4,6,'dd9560');oval(x-1,y-1,3,5,cream);rect(x-2,y-3,2,2,'ffffff')}
function loaf(x,y){
 oval(x,y,10,6,ink);oval(x,y,9,5,wood);oval(x,y-1,8,4,'ef932f')
 rect(x-6,y-4,12,2,sun)
 for(let i=-5;i<6;i+=5){rect(x+i,y-4,2,3,cream);rect(x+i-1,y-2,2,2,light)}
}
function basket(){
 for(let j=0;j<4;j++){rim(3+j,17+j*3,26-j*2,5,wood);rect(5+j,18+j*3,14,1,oak)}
 plank(2,16,28)
 for(let x of [9,21])rect(x,21,2,6,light)
}
// 0: construction barrier
for(let x of [6,22])rim(x,7,4,22,oak)
plank(2,19,28);rim(1,8,30,9,cream)
for(let x of [4,12,20])for(let y=0;y<7;y++)rect(x+4-Math.floor(y/2),9+y,4,1,red)
for(let x of [6,22]){rim(x,3,4,5,sun);rect(x+1,4,1,2,cream)}
// 1: working hourglass
tile=1
for(let i=0;i<10;i++){
 const d=2+Math.floor(i*.85)
 for(let y of [15-i,16+i]){
  rect(16-d,y,d*2,1,ink);rect(17-d,y,2*d-2,1,i<5||y>=21?sun:sky);rect(17-d,y,1,1,cream)
 }
}
plank(4,2,24);plank(4,25,24)
// 2: eggs
tile=2;egg(16,10);egg(9,14);egg(23,14);basket()
// 3: flour
tile=3
rim(8,4,16,6,light);rim(10,9,12,4,red)
oval(16,20,12,10,ink);oval(16,20,11,9,'d79557');oval(14,19,9,8,cream)
rect(15,15,2,11,wood)
for(let i=0;i<3;i++){rect(12,16+i*3,3,2,oak);rect(17,15+i*3,3,2,wood)}
// 4: baked bread
tile=4;loaf(14,10);loaf(19,16);basket()
// 5: harvest cup
tile=5
for(let x of [7,25]){oval(x,11,6,6,ink);oval(x,11,5,5,sun);oval(x,11,3,3,ink)}
rim(13,18,6,10,sun);rim(6,25,20,6,wood);rect(10,26,12,3,sun)
for(let i=0;i<6;i++){
 const d=10-Math.floor(i*i/5)
 rect(16-d,5+i*3,d*2,4,ink);rect(17-d,5+i*3,2*d-2,3,'df7627');rect(17-d,5+i*3,d,3,sun)
}
rim(5,3,22,5,sun);rect(7,4,17,1,cream);shine(11,10);shine(26,4)
// 6-8: active feed, milling and fire
tile=6
for(let i=0;i<3;i++)for(let j=0;j<5;j++){const x=9+i*5,y=3+j*4;rim(x,y,6,5,sun);rect(x+1,y+1,2,1,cream)}
for(let j=0;j<6;j++)for(let x of [3+j*2,24-j*2]){rect(x,11+j*3,5,4,green);rect(x+1,11+j*3,2,3,lime)}
tile=7
for(let i=0;i<11;i++)for(let s of [-1,1]){
 rim(13+s*i,12-i,6,4,light);rim(13+s*i,16+i,6,4,light)
}
oval(16,16,5,5,ink);oval(16,16,4,4,wood);oval(15,15,2,2,sun)
tile=8
for(let [x,y,r,c] of [[16,20,11,ink],[16,20,10,red],[16,22,7,'ff9328'],[16,24,4,sun]]){
 oval(x,y,r,r,c)
 for(let j=0;j<r;j++)rect(x-2+Math.floor(j/3),y-r-j+2,Math.max(1,r-j),3,c)
}
shine(15,24)
// 9-11: produce, ready check, tied delivery
tile=9
for(let [x,y] of [[16,9],[9,14],[23,14]]){oval(x,y,6,6,ink);oval(x,y,5,5,red);rect(x-3,y-2,2,2,'ff9c65');rect(x-3,y-5,7,2,green);rect(x,y-7,2,4,lime)}
basket()
tile=10
oval(16,16,14,14,ink);oval(16,16,13,13,cream);oval(16,16,11,11,green);oval(16,15,10,10,'67ad32')
for(let i=0;i<6;i++)rect(7+i,14+i,4,4,cream)
for(let i=0;i<11;i++)rect(12+i,19-i,4,4,cream)
tile=11
rim(4,11,24,18,oak);plank(2,8,28);rect(13,9,6,19,'a83028');rect(14,9,3,18,red)
for(let x of [10,22]){oval(x,6,5,4,ink);oval(x,6,4,3,red);oval(x,6,2,1,sun)}
rim(13,5,6,6,sun)
function u32(v){const b=Buffer.alloc(4);b.writeUInt32BE(v);return b}
function chunk(id,bytes){const body=Buffer.concat([Buffer.from(id),bytes]);return Buffer.concat([u32(bytes.length),body,u32(crc32(body))])}
mkdirSync('assets/buildings',{recursive:true})
writeFileSync('assets/buildings/production.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])])),chunk('IDAT',deflateSync(data)),chunk('IEND',Buffer.alloc(0))]))

