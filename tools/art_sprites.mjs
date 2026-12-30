// Detailed shaded pixel-art generators for Tiny Acres (characters, crops, hen, fence, app icon).
// All character colors use exact palette keys matched by assets/characters/dyes.gdshader.

export const PAL = {
  ink: '482639',
  // Skin (dye0)
  skin: 'ffbf84',
  skinSh: 'e29c68',
  skinHi: 'ffe0b2',
  blush: 'f29078',
  // Hair (dye1)
  hair: 'a85932',
  hairSh: '7d3e20',
  hairHi: 'cf7c4e',
  // Shirt (dye2)
  shirt: 'd84932',
  shirtSh: 'a33020',
  shirtHi: 'f07058',
  // Pants / Overalls (dye3)
  pants: '3a90d2',
  pantsSh: '26649c',
  pantsHi: '63b2ec',
  // Boots (dye4)
  boots: '6e3829',
  bootsSh: '4a2318',
  bootsHi: '965540',
  // Eyes (dye5)
  eye: '292139',
  // Fixed accent colors (tools, straw hat, cap, details)
  gold: 'ffc445',
  goldSh: 'd8852b',
  goldHi: 'ffed93',
  straw: 'ffda69',
  strawSh: 'cf7426',
  strawHi: 'ffed93',
  bandRed: 'd84932',
  bandRedSh: 'a33020',
  capGreen: '73ad32',
  capGreenSh: '4d7c22',
  capGreenHi: '99cf52',
  white: 'fff2d5',
  steel: 'bdcbd6',
  steelHi: 'eef5fa',
  steelSh: '7f93a3',
  wood: '99552d',
  woodSh: '542d1b',
  woodHi: 'd59253',
  water: '71dfff',
  waterHi: 'd8f6ff',
  leaf: '73ad32',
  leafSh: '287248',
  leafHi: 'a6d959',
};

export function createCanvasTools() {
  let w = 0, h = 0, ox = 0, oy = 0, bytes = null;

  function canvas(width, height) {
    w = width; h = height; ox = 0; oy = 0;
    bytes = Buffer.alloc((4 * w + 1) * h);
  }
  function setOrigin(x, y) { ox = x; oy = y; }
  function px(x, y, c) {
    if (!c) return;
    const ix = Math.round(x + ox), iy = Math.round(y + oy);
    if (ix >= 0 && iy >= 0 && ix < w && iy < h) {
      bytes.writeUInt32BE(parseInt(c + 'ff', 16), iy * (4 * w + 1) + 1 + 4 * ix);
    }
  }
  function clearPx(x, y) {
    const ix = Math.round(x + ox), iy = Math.round(y + oy);
    if (ix >= 0 && iy >= 0 && ix < w && iy < h) {
      bytes.writeUInt32BE(0, iy * (4 * w + 1) + 1 + 4 * ix);
    }
  }
  function box(x, y, a, b, c) {
    const rgba = parseInt(c + 'ff', 16);
    for (let j = y + oy; j < y + oy + b; j++) {
      for (let i = x + ox; i < x + ox + a; i++) {
        if (i >= 0 && j >= 0 && i < w && j < h) {
          bytes.writeUInt32BE(rgba, j * (4 * w + 1) + 1 + 4 * i);
        }
      }
    }
  }
  function block(x, y, a, b, c, hi, sh) {
    box(x, y, a, b, PAL.ink);
    box(x + 1, y + 1, a - 2, b - 2, c);
    if (hi && a > 2 && b > 2) box(x + 1, y + 1, a - 2, 1, hi);
    if (sh && a > 2 && b > 2) box(x + 1, y + b - 2, a - 2, 1, sh);
  }
  function disc(cx, cy, r, c) {
    for (let i = -r; i <= r; i++) {
      const d = Math.floor(Math.sqrt(r * r - i * i));
      box(cx - d, cy + i, 2 * d + 1, 1, c);
    }
  }
  function oval(cx, cy, rx, ry, c) {
    for (let j = -ry; j <= ry; j++) {
      for (let i = -rx; i <= rx; i++) {
        if ((i * i) / (rx * rx + 0.25) + (j * j) / (ry * ry + 0.25) <= 1.0) {
          px(cx + i, cy + j, c);
        }
      }
    }
  }
  // Auto-outline any non-transparent pixel with ink where neighbor is empty
  function outlineRect(x0, y0, rw, rh, inkHex = PAL.ink) {
    const snap = Buffer.from(bytes);
    const inkRgba = parseInt(inkHex + 'ff', 16);
    const isOpaque = (gx, gy) => {
      if (gx < 0 || gy < 0 || gx >= w || gy >= h) return false;
      return snap[gy * (4 * w + 1) + 1 + 4 * gx + 3] > 0;
    };
    for (let j = y0; j < y0 + rh; j++) {
      for (let i = x0; i < x0 + rw; i++) {
        if (i < 0 || j < 0 || i >= w || j >= h) continue;
        if (isOpaque(i, j)) continue;
        if (isOpaque(i - 1, j) || isOpaque(i + 1, j) || isOpaque(i, j - 1) || isOpaque(i, j + 1)) {
          bytes.writeUInt32BE(inkRgba, j * (4 * w + 1) + 1 + 4 * i);
        }
      }
    }
  }
  function getBuffer() { return { w, h, bytes }; }
  return { canvas, setOrigin, px, clearPx, box, block, disc, oval, outlineRect, getBuffer };
}

// Directions: 0=E, 1=SE, 2=S, 3=SW, 4=W, 5=NW, 6=N, 7=NE
export function generateCharacterSheets(savePng) {
  const t = createCanvasTools();
  const edge='5b3022';
  // Sample each row at the pixel center. A circular cap ends in a chord.
  t.oval=(x,y,rx,ry,color)=>{
    for(let j=-ry;j<=ry;j++){
      const r=Math.floor((rx+.5)*Math.sqrt(1-(j/(ry+.5))**2));
      t.box(x-r,y+j,2*r+1,1,color);
    }
  };
  t.disc=(x,y,r,color)=>t.oval(x,y,r,r,color);
  const rows=(x,y,radii,color)=>radii.forEach((r,j)=>t.box(x-r,y+j,2*r+1,1,color));
  const shoe=(x,y)=>{
    rows(x,y,[2,3,4,4,4,3],edge);
    rows(x,y+1,[2,3,3,3],PAL.bootsSh);
    rows(x,y+1,[2,3,3],PAL.boots);
    t.box(x-2,y+2,3,1,PAL.bootsHi);
  };
  const actions = { idle: 4, walk: 8, chop: 6, mine: 6, dig: 6, sow: 5, pick: 5, water: 8, wave: 6 };

  for (const [name, n] of Object.entries(actions)) {
    t.canvas(64 * n, 512);
    for (let dir = 0; dir < 8; dir++) {
      for (let frame = 0; frame < n; frame++) {
        const fx = frame * 64;
        const fy = dir * 64;
        const xDir = [2, 1, 0, -1, -2, -1, 0, 1][dir];
        const back = dir >= 5;
        const sideView = dir === 0 || dir === 4;
        const stride = name === 'walk' ? Math.round(3 * Math.sin((frame * Math.PI) / 4)) : 0;
        const swing = n > 1 ? Math.round(7 * Math.sin((frame * Math.PI) / (n - 1))) : 0;
        const bob = name === 'walk'
          ? (Math.abs(stride) >> 1)
          : name === 'idle'
            ? (frame % 3 === 1 ? 1 : 0)
            : Math.floor(swing / 3);

        t.setOrigin(fx, fy);

        // --- LEGS & BOOTS (feet anchored at y = 54) ---
        if (sideView) {
          // Side view: legs overlap slightly with clear stride
          for (const leg of [-1, 1]) {
            const lx = 32 + leg * (2+Math.round(stride * 1.4)) - 3;
            const ly = 44 + Math.min(0, leg * stride);
            t.block(lx, ly, 7, 7, leg === -1 ? PAL.pantsSh : PAL.pants, PAL.pants, PAL.pantsSh);
            shoe(lx+3+Math.sign(xDir),ly+4);
          }
        } else {
          for (const side of [-1, 1]) {
            const dx = side * 4 + Math.round((xDir * stride) / 3);
            const dy = Math.min(0, side * stride);
            t.block(29 + dx, 43 + dy, 7, 7, PAL.pants, PAL.pantsHi, PAL.pantsSh);
            shoe(32+dx+side,48+dy);
          }
        }

        // Apply body bob for torso, arms, head
        t.setOrigin(fx, fy + bob);

        // --- BACKPACK / BACK DETAIL (on back views, subtle strap hint) ---
        // --- TORSO (shirt + overalls) ---
        const torsoW = sideView ? 14 : 18;
        const torsoX = 32 - (torsoW >> 1) + Math.sign(xDir);
        t.block(torsoX, 31, torsoW, 13, PAL.shirt, PAL.shirtHi, PAL.shirtSh);
        // Overalls bib & pants base
        t.box(torsoX + 2, 37, torsoW - 4, 6, PAL.pants);
        t.box(torsoX + 2, 41, torsoW - 4, 2, PAL.pantsSh);
        t.box(torsoX+2,43,torsoW-4,3,PAL.pants);
        t.box(torsoX+3,45,torsoW-6,1,PAL.pantsSh);
        if (back) {
          // Crossed straps turn with the shoulders. Keep the lit edge on the left.
          for (let k=0;k<6;k++) {
            t.box(torsoX+2+k,32+k,3,1,PAL.pantsHi);
            t.box(torsoX+13-k,32+k,3,1,PAL.pantsSh);
          }
          t.box(torsoX+2,39,14,2,PAL.pantsSh);
          t.box(torsoX+4,39,4,1,PAL.pantsHi);
        } else if (!sideView) {
          // Straps + gold buttons
          t.box(torsoX + 2, 32, 2, 6, PAL.pants);
          t.box(torsoX + torsoW - 4, 32, 2, 6, PAL.pants);
          t.box(torsoX + 2, 36, 2, 2, PAL.gold);
          t.box(torsoX + torsoW - 4, 36, 2, 2, PAL.gold);
          // Front pocket
          t.box(30, 39, 4, 3, PAL.pantsHi);
          t.box(30, 41, 4, 1, PAL.pantsSh);
        } else {
          t.box(torsoX + 4, 32, 3, 6, PAL.pants);
          t.px(torsoX + 5, 37, PAL.gold);
        }

        // Rounded sleeves, mittens and a small outward swing.
        const round=(x,y,w,h,c)=>{
          t.oval(x,y,w,h,edge);
          t.oval(x,y,w-1,h-1,c);
        };
        for (const side of sideView ? [-Math.sign(xDir)] : [-1,1]) {
          const waving=name==='wave' && (sideView || side===1);
          const reach=waving ? swing : 0;
          const ax=sideView ? 32+side*2+Math.round(stride*.8) : 32+side*9+xDir;
          const ay=37-Math.round(side*stride*.65);
          const handX=ax+side*(2+reach);
          const handY=ay+5-reach*2;
          const mx=Math.round((ax+handX)/2),my=Math.round((ay+handY)/2);
          // Paint the outline of the whole arm before the interior.
          t.oval(ax,ay,4,5,edge);
          t.oval(mx,my,4,4,edge);
          t.oval(handX,handY,3,4,edge);
          t.oval(mx,my,3,3,PAL.shirtSh);
          t.oval(ax,ay,3,4,PAL.shirt);
          t.oval(ax-1,ay-1,2,1,PAL.shirtHi);
          t.oval(handX,handY,2,3,PAL.skinSh);
          t.oval(handX,handY-1,2,2,PAL.skin);
          t.box(handX-1,handY-2,2,1,PAL.skinHi);
        }

        // The widest part of the face sits below the eyes.
        for (const side of [-1,1]) {
          if (xDir) continue;
          const ear=32+side*12;
          rows(ear,21,[1,2,3,3,3,3,2,1],edge);
          rows(ear,22,[1,2,2,2,2,1],PAL.skin);
        }
        const widths=[4,7,9,10,11,12,12,13,13,13,13,13,13,13,13,13,14,14,14,14,13,13,12,11,9,7,4];
        const cx=32+Math.sign(xDir);
        for(let j=0;j<widths.length;j++){
          const r=widths[j]-(sideView?1:0);
          const y=9+j;
          t.box(cx-r,y,2*r+1,1,edge);
          if(j===0||j===widths.length-1)continue;
          const inner=Math.min(r-1,widths[j-1],widths[j+1]);
          t.box(cx-inner,y,inner*2+1,1,back?PAL.hairSh:PAL.skinSh);
          if(j<24)t.box(cx-inner,y,inner*2,1,back?PAL.hair:PAL.skin);
          if(!back && j>=19 && j<24){
            t.px(cx-inner,y,PAL.skinSh);
            t.px(cx+inner-1,y,PAL.skinSh);
          }
          if(!xDir && j>=14 && j<=16){
            for(const side of [-1,1]) t.box(cx+side*13-1,y,3,1,back?PAL.hairSh:PAL.skinSh);
          }
        }
        if(back){
          t.oval(cx-3,18,9,6,PAL.hairHi);
          for(let k=-2;k<=2;k++)t.box(cx+4*k,29-Math.abs(k),3,3,PAL.hairSh);
        }else{
          t.oval(cx,14,11,5,PAL.hair);
          for(const side of [-1,1]){
            if(sideView && side===Math.sign(xDir))continue;
            const lock=cx+side*11;
            t.oval(lock,17,3,4,PAL.hairSh);
            t.oval(lock-1,17,2,4,PAL.hair);
            t.box(lock-2,18,2,2,PAL.hairHi);
          }
        }
        if (xDir) {
          const ear=32-Math.sign(xDir)*(sideView?6:12);
          round(ear,25,3,3,PAL.skin);
          t.box(ear-1,25,2,2,PAL.skinSh);
        }

        // --- TOOLS / ACTION PROPS ---
        const handX = xDir < 0 ? 18 : 44;
        const handY = 38;
        if (name === 'water') {
          const canX = xDir < 0 ? 12 : 41;
          const canY = 34;
          // Watering can body
          t.block(canX, canY, 11, 9, PAL.pants, PAL.pantsHi, PAL.pantsSh);
          // Handle
          t.box(canX + 2, canY - 3, 7, 3, edge);
          t.box(canX + 3, canY - 2, 5, 2, PAL.pantsHi);
          // Spout
          const spoutX = xDir < 0 ? canX - 5 : canX + 10;
          t.box(spoutX, canY + 2, 6, 3, edge);
          t.box(spoutX + 1, canY + 3, 4, 1, PAL.pantsHi);
          // Water droplets on frames 3..5
          if (frame >= 3 && frame <= 5) {
            const dropX = xDir < 0 ? spoutX - 1 : spoutX + 5;
            const dy = (frame - 3) * 3;
            t.box(dropX, canY + 6 + dy, 2, 3, PAL.water);
            t.px(dropX, canY + 6 + dy, PAL.waterHi);
            t.box(dropX + (xDir < 0 ? -2 : 2), canY + 9 + dy, 2, 2, PAL.water);
          }
        } else if (name === 'chop' || name === 'mine' || name === 'dig') {
          const toolY = 20 + swing * 2;
          const handleX = xDir < 0 ? 17 : 44;
          // Wooden handle
          t.block(handleX, toolY, 4, 18, PAL.wood, PAL.woodHi, PAL.woodSh);
          // Steel head
          const headX = xDir < 0 ? handleX - 5 : handleX - 2;
          if (name === 'chop') {
            t.block(headX, toolY - 1, 9, 7, PAL.steel, PAL.steelHi, PAL.steelSh);
          } else if (name === 'mine') {
            t.block(handleX - 4, toolY - 1, 12, 4, PAL.steel, PAL.steelHi, PAL.steelSh);
          } else {
            t.block(headX, toolY - 1, 8, 5, PAL.steel, PAL.steelHi, PAL.steelSh);
          }
        } else if (name === 'sow' || name === 'pick') {
          const propX = xDir < 0 ? 16 : 46;
          const propY = 37 + Math.round(swing * 0.5);
          t.disc(propX, propY, 3, edge);
          t.disc(propX, propY, 2, name === 'sow' ? PAL.gold : PAL.leaf);
          t.px(propX - 1, propY - 1, name === 'sow' ? PAL.goldHi : PAL.leafHi);
        }
      }
    }
    const { w, h, bytes } = t.getBuffer();
    savePng('characters/' + name, w, h, bytes);
  }

  // --- SHARED HEAD LAYERS (9 cols x 8 directions = 576 x 512) ---
  // Cols 0..5: 6 unisex hair styles (Corto clásico, Rizado/Afro, Flequillo/Media melena, Despeinado, Coleta/Moño bajo, Tazón/Tupé)
  // Col 6: No hat (empty)
  // Col 7: Sombrero de paja
  // Col 8: Gorra agrícola
  t.canvas(64 * 9, 512);
  for (let d = 0; d < 8; d++) {
    const back = d >= 5;
    const side = d === 0 || d === 4;
    const xDir = [2, 1, 0, -1, -2, -1, 0, 1][d];
    for (let i = 0; i < 9; i++) {
      t.setOrigin(i * 64, d * 64);
      if (i < 6) {
        // Draw hair style i for direction d
        if (i === 0) {
          // Corto clásico: neat parted top & tapered back
          t.oval(32, 13, 12, 4, PAL.hair);
          t.box(23, 10, 14, 2, PAL.hairHi);
          if (back) {
            t.oval(32, 19, 12, 8, PAL.hair);
            t.box(24, 24, 16, 4, PAL.hairSh);
          } else if (side) {
            const bx = d === 0 ? 20 : 35;
            t.oval(bx+4,17,5,5,PAL.hair);
            t.oval(bx+3,19,3,3,PAL.hairSh);
          } else {
            // Parted bangs above eyes (y <= 17)
            t.oval(25,15,5,4,PAL.hair);
            t.oval(39,15,5,4,PAL.hair);
            t.oval(32,16,4,3,PAL.hair);
            t.box(30,17,3,1,PAL.hairHi);
            t.box(27, 13, 10, 3, PAL.hairHi);
            t.box(20, 16, 2, 7, PAL.hairSh);
            t.box(42, 16, 2, 7, PAL.hairSh);
          }
        } else if (i === 1) {
          // Rizado / Afro: cohesive rounded curly silhouette
          t.oval(32, 13, 13, 6, PAL.hair);
          for (const [cx, cy, r] of [[24, 11, 4], [32, 9, 4], [40, 11, 4], [20, 15, 3], [44, 15, 3]]) {
            t.disc(cx, cy, r, PAL.hair);
            t.disc(cx - 1, cy - 1, Math.max(1, r - 2), PAL.hairHi);
          }
          if (back) {
            t.oval(32, 20, 12, 8, PAL.hair);
            t.box(22, 24, 20, 4, PAL.hairSh);
          } else if (!side) {
            t.box(22, 13, 20, 3, PAL.hair);
            t.box(20, 17, 3, 7, PAL.hairSh);
            t.box(41, 17, 3, 7, PAL.hairSh);
          }
        } else if (i === 2) {
          // Flequillo / Media melena: straight bangs + shoulder-length side locks
          t.oval(32, 13, 12, 4, PAL.hair);
          t.box(27,9,10,2,PAL.hair);
          t.box(24, 10, 14, 2, PAL.hairHi);
          if (back) {
            t.oval(32, 21, 12, 10, PAL.hair);
            t.box(22, 26, 20, 6, PAL.hairSh);
          } else if (side) {
            const bx = d === 0 ? 19 : 34;
            t.oval(bx+5,21,5,9,PAL.hair);
            t.oval(bx+5,27,4,3,PAL.hairSh);
          } else {
            t.box(22, 13, 20, 4, PAL.hair);
            t.box(24, 13, 16, 2, PAL.hairHi);
            for(const x of [20,44]){
              t.oval(x,22,2,8,PAL.hair);
              t.oval(x,28,2,3,PAL.hairSh);
            }
          }
        } else if (i === 3) {
          // Despeinado: soft curls
          t.oval(32, 13, 12, 4, PAL.hair);
          for (const [sx, sy] of [[24, 9], [31, 7], [38, 9], [20, 12], [43, 12]]) {
            t.oval(sx+1,sy+3,3,3,PAL.hair);
            t.px(sx + 1, sy, PAL.hairHi);
          }
          if (back) {
            t.oval(32, 20, 12, 8, PAL.hair);
            t.box(23, 25, 18, 4, PAL.hairSh);
          } else if (!side) {
            t.oval(24,16,3,3,PAL.hair);
            t.oval(32,15,3,3,PAL.hair);
            t.oval(39,16,3,3,PAL.hair);
          }
        } else if (i === 4) {
          // Coleta / Moño bajo: front bangs + low bun/ponytail
          t.oval(32, 13, 12, 4, PAL.hair);
          t.box(27,9,10,2,PAL.hair);
          t.box(24, 10, 14, 2, PAL.hairHi);
          if (back) {
            t.oval(32, 20, 11, 8, PAL.hair);
            t.disc(32, 27, 5, PAL.hairSh);
            t.disc(32, 26, 4, PAL.hair);
            t.box(29, 22, 6, 2, PAL.bandRed);
          } else if (side) {
            const bx = d === 0 ? 16 : 42;
            t.disc(bx, 25, 5, PAL.hair);
            t.box(d === 0 ? 20 : 34, 13, 10, 12, PAL.hair);
          } else {
            t.box(21, 13, 8, 4, PAL.hair);
            t.box(35, 13, 8, 4, PAL.hair);
            // Keep the bun behind the head. Only its outer edge is visible at 45°.
            if (xDir) {
              const bx=32-xDir*16;
              t.disc(bx,21,4,PAL.hairSh);
              t.disc(bx-1,20,3,PAL.hair);
              t.box(bx-1,18,2,2,PAL.hairHi);
            }
            t.oval(26,15,5,4,PAL.hair);
            t.oval(38,15,5,4,PAL.hair);
            t.box(23,13,4,1,PAL.hairHi);
          }
        } else {
          // Tazón / Tupé: rounded bowl cut with curved bangs
          t.oval(32, 13, 13, 5, PAL.hair);
          t.box(27,8,10,2,PAL.hair);
          t.box(24, 9, 16, 3, PAL.hairHi);
          if (back) {
            t.oval(32, 19, 12, 7, PAL.hair);
            t.box(21, 22, 22, 3, PAL.hairSh);
          } else if (!side) {
            t.box(20, 14, 24, 3, PAL.hair);
            t.box(20, 16, 3, 5, PAL.hairSh);
            t.box(41, 16, 3, 5, PAL.hairSh);
          }
        }
        t.outlineRect(i * 64 + 12, d * 64 + 4, 40, 32,edge);
      } else if (i === 7) {
        // Rounded crown, curved band and rolled ends. No isolated straw tips.
        const brim=32+Math.sign(xDir);
        rows(32,4,[4,7,9,10,11,11,12,12,12,12,11,10],PAL.strawSh);
        rows(31,4,[3,6,8,9,10,10,11,11,11,11],PAL.straw);
        t.oval(28,7,5,1,PAL.strawHi);
        for(let x=-17;x<=17;x++){
          const y=13+Math.round((x-3)**2/110);
          const d=Math.abs(x);
          if(d<=11){
            t.box(brim+x,y-3,1,3,PAL.bandRedSh);
            t.box(brim+x,y-3,1,2,PAL.bandRed);
          }
          const tip=d===17;
          const start=y+(x===17?1:0);
          t.box(brim+x,start,1,tip?3:d===16?4:5,PAL.strawSh);
          t.box(brim+x,start,1,tip?1:3,PAL.straw);
          if(x<6&&!tip)t.px(brim+x,start,PAL.strawHi);
        }
        if(back)t.oval(32+xDir*5,12,2,2,PAL.bandRed);
        t.outlineRect(i*64+11,d*64+2,42,23,edge);
      } else if (i === 8) {
        // Gorra agrícola (Farm cap): green & cream cap with directional visor
        t.oval(32, 12, 11, 5, PAL.capGreen);
        t.box(25, 8, 12, 3, PAL.capGreenHi);
        // Cream front panel when facing front/side
        if (!back) {
          t.box(26 + xDir * 2, 10, 12, 5, PAL.white);
          t.box(30 + xDir * 2, 12, 4, 2, PAL.bandRed);
        }
        // Visor pointing in direction d
        if (back) {
          t.box(24, 15, 16, 2, PAL.capGreenSh);
          t.box(28, 13, 8, 2, PAL.white);
        } else {
          const vx = 23 + xDir * 4;
          rows(vx+9,14,[6,8,9,9,7],PAL.capGreenSh);
          t.box(vx + 2, 15, 14, 1, PAL.capGreen);
        }
        t.outlineRect(i * 64 + 12, d * 64 + 4, 40, 18,edge);
      }
    }
  }
  const hb = t.getBuffer();
  savePng('characters/head', hb.w, hb.h, hb.bytes);
}

export function generateFarmDetails(savePng) {
  const t = createCanvasTools();

  // --- CROPS (6 stages x 5 crops = 192 x 160) ---
  // 0: Rábano, 1: Zanahoria, 2: Trigo, 3: Maíz, 4: Tomate
  t.canvas(32 * 6, 32 * 5);
  for (let i = 0; i < 5; i++) {
    for (let j = 0; j < 6; j++) {
      t.setOrigin(j * 32, i * 32);
      if (j === 0) {
        // Seeds in soil
        t.box(12, 24, 3, 2, PAL.gold);
        t.box(17, 25, 3, 2, PAL.goldSh);
        t.box(14, 22, 2, 2, PAL.goldHi);
      } else if (j === 1) {
        // Tiny sprout
        t.box(15, 21, 2, 6, PAL.leafSh);
        t.box(12, 19, 3, 3, PAL.leaf);
        t.box(17, 20, 3, 2, PAL.leafHi);
      } else {
        // Growing & mature plants per crop type
        if (i === 0) {
          // Rábano: leafy crown + plump red/white bulb
          const r = j >= 4 ? 5 : 3;
          for (let k = -1; k <= 1; k++) {
            t.oval(16 + k * 4, 16 - j, 3, 4, k === 0 ? PAL.leafHi : PAL.leaf);
          }
          if (j >= 3) {
            t.disc(16, 23, r, 'df3450');
            t.box(14, 25, 4, 3, PAL.white);
            t.px(14, 20, PAL.white);
          }
        } else if (i === 1) {
          // Zanahoria: feathery green tops + bright orange root peeking
          for (let k = -1; k <= 1; k++) {
            t.box(15 + k * 3, 10 + (6 - j), 2, 10, k === 0 ? PAL.leafHi : PAL.leaf);
          }
          if (j >= 3) {
            t.box(13, 20, 6, 5, 'f68a18');
            t.box(14, 25, 4, 3, 'd8660c');
            t.px(14, 21, PAL.goldHi);
          }
        } else if (i === 2) {
          // Trigo: tall stalks turning golden
          const col = j >= 4 ? PAL.gold : PAL.leaf;
          const hi = j >= 4 ? PAL.goldHi : PAL.leafHi;
          for (const sx of [11, 16, 21]) {
            t.box(sx, 27 - j * 3, 2, j * 3, j >= 4 ? PAL.goldSh : PAL.leafSh);
            if (j >= 3) {
              t.box(sx - 1, 23 - j * 3, 4, 6, col);
              t.px(sx, 24 - j * 3, hi);
            }
          }
        } else if (i === 3) {
          // Maíz: tall green stalk with yellow corn cobs
          t.box(15, 27 - j * 3, 3, j * 3, PAL.leafSh);
          t.box(10, 17, 5, 3, PAL.leaf);
          t.box(18, 15, 5, 3, PAL.leafHi);
          if (j >= 4) {
            t.box(12, 13, 4, 7, PAL.gold);
            t.box(17, 11, 4, 7, PAL.goldHi);
          }
        } else {
          // Tomate: leafy bush with red tomatoes
          t.oval(16, 18, 7 + (j > 3 ? 2 : 0), 6, PAL.leaf);
          t.oval(14, 15, 4, 3, PAL.leafHi);
          if (j >= 3) {
            const c = j === 3 ? PAL.leafHi : 'e94922';
            t.disc(12, 19, 3, c);
            t.disc(20, 17, 3, c);
            t.disc(16, 22, 3, c);
            if (j >= 4) {
              t.px(11, 18, PAL.white);
              t.px(19, 16, PAL.white);
            }
          }
        }
      }
      t.outlineRect(j * 32, i * 32, 32, 32);
    }
  }
  const cb = t.getBuffer();
  savePng('crops/stages', cb.w, cb.h, cb.bytes);

  // --- HEN (6 cols x 4 dirs = 192 x 128) ---
  t.canvas(6 * 32, 4 * 32);
  for (let d = 0; d < 4; d++) {
    for (let j = 0; j < 6; j++) {
      t.setOrigin(j * 32, d * 32);
      const step = j % 2;
      const peck = j === 3 || j === 4 ? 2 : 0;
      const headX = d === 2 ? 10 : d === 0 ? 22 : 16;
      // Legs
      t.box(12, 24, 2, 4 - step, PAL.gold);
      t.box(18, 24, 2, 3 + step, PAL.goldSh);
      // Plump body
      t.oval(16, 19, 8, 6, PAL.white);
      t.oval(17, 21, 6, 3, 'e9dcc4');
      // Wing
      t.oval(15, 19, 4, 3, 'dfd0b4');
      // Head & comb
      t.disc(headX, 11 + peck, 5, PAL.white);
      t.box(headX - 2, 5 + peck, 4, 3, PAL.bandRed);
      if (d !== 3) {
        t.px(headX + (d === 2 ? -2 : 2), 10 + peck, PAL.ink);
        t.box(headX + (d === 2 ? -5 : 3), 12 + peck, 3, 2, PAL.gold);
      }
      t.outlineRect(j * 32, d * 32, 32, 32);
    }
  }
  const henb = t.getBuffer();
  savePng('animals/hen', henb.w, henb.h, henb.bytes);

  // --- FENCE (16 bitmasks x 32x32 = 512 x 32) ---
  t.canvas(16 * 32, 32);
  for (let mask = 0; mask < 16; mask++) {
    t.setOrigin(mask * 32, 0);
    for (let d = 0; d < 4; d++) {
      if (mask & (1 << d)) {
        for (let k = 0; k < 16; k++) {
          const rx = 15 + (d & 1 ? k : -k);
          const ry = 12 + (d < 2 ? -1 : 1) * (k >> 1);
          t.box(rx, ry, 2, 3, PAL.wood);
          t.px(rx, ry, PAL.woodHi);
        }
      }
    }
    t.block(13, 6, 6, 16, PAL.woodHi, PAL.goldHi, PAL.wood);
    t.outlineRect(mask * 32, 0, 32, 32);
  }
  const fb = t.getBuffer();
  savePng('decorations/fence', fb.w, fb.h, fb.bytes);
}

// 1024x1024 App Icon based on Identidad Visual V.1.0 (3 carrots on isometric grass tile)
export function generateAppIcon(savePng) {
  const S = 64; // Draw crisp 64x64 pixel art, then nearest-upscale 16x to 1024x1024
  const t = createCanvasTools();
  t.canvas(S, S);
  // Green rounded-square background (#73AD32 with #4d7c22 bevel and #542D1B border)
  for (let y = 0; y < S; y++) {
    for (let x = 0; x < S; x++) {
      const dx = Math.max(0, Math.abs(x - 31.5) - 22);
      const dy = Math.max(0, Math.abs(y - 31.5) - 22);
      const dist = Math.sqrt(dx * dx + dy * dy);
      if (dist <= 9.5) {
        let c = PAL.capGreen;
        if (dist > 7.8) c = PAL.woodSh;
        else if (y < 10) c = PAL.capGreenHi;
        else if (y > 54) c = PAL.capGreenSh;
        t.px(x, y, c);
      }
    }
  }
  // Isometric soil/grass diamond in center
  for (let y = 24; y <= 50; y++) {
    const halfW = y <= 37 ? (y - 24) * 2 + 2 : (50 - y) * 2 + 2;
    const wClamped = Math.min(24, halfW);
    for (let x = 32 - wClamped; x <= 32 + wClamped; x++) {
      const isEdge = x === 32 - wClamped || x === 32 + wClamped || y === 24 || y === 50;
      const isSoilRim = y > 37 && (y > 43 || Math.abs(x - 32) > wClamped - 3);
      t.px(x, y, isEdge ? PAL.ink : isSoilRim ? PAL.wood : PAL.capGreenHi);
    }
  }
  // Inner brown soil patch
  for (let y = 29; y <= 41; y++) {
    const hw = Math.min(12, y <= 35 ? (y - 29) * 2 + 2 : (41 - y) * 2 + 2);
    t.box(32 - hw, y, hw * 2, 1, PAL.wood);
  }
  // Three bright carrots
  for (const [cx, cy] of [[24, 30], [32, 27], [40, 30]]) {
    t.box(cx - 2, cy - 6, 5, 5, PAL.leafHi);
    t.box(cx - 1, cy - 7, 3, 2, PAL.leaf);
    t.block(cx - 2, cy - 1, 5, 7, 'f68a18', PAL.gold, 'c65d0b');
    t.box(cx - 1, cy + 6, 3, 2, 'c65d0b');
  }
  // Two white flowers on grass corners
  for (const [fx, fy] of [[18, 37], [46, 37]]) {
    t.box(fx - 1, fy - 1, 3, 3, PAL.white);
    t.px(fx, fy, PAL.gold);
  }

  const small = t.getBuffer().bytes;
  const bigW = 1024, bigH = 1024, scale = 16;
  const bigBytes = Buffer.alloc((4 * bigW + 1) * bigH);
  for (let y = 0; y < S; y++) {
    for (let x = 0; x < S; x++) {
      const rgba = small.readUInt32BE(y * (4 * S + 1) + 1 + 4 * x);
      for (let sy = 0; sy < scale; sy++) {
        const rowOff = (y * scale + sy) * (4 * bigW + 1) + 1;
        for (let sx = 0; sx < scale; sx++) {
          bigBytes.writeUInt32BE(rgba, rowOff + 4 * (x * scale + sx));
        }
      }
    }
  }
  savePng('branding/icon_1024', bigW, bigH, bigBytes);
}
