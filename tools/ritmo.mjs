// Propuesta de niveles 11 a 99 y simulación de su ritmo. Solo diseño: el juego no lee este archivo.
//   node tools/ritmo.mjs          tabla de ritmo y comprobaciones
//   node tools/ritmo.mjs tabla    tabla de niveles en Markdown (sección 5 de PLAN_NIVELES.md)
// Los valores hasta el nivel 10 copian core/catalog.gd.
import assert from 'node:assert'

const H = 3600
// id: [nivel, segundos, coste, venta, XP]
const CROPS = {
  radish: [0, 60, 2, 5, 1], carrot: [1, 300, 5, 14, 2], wheat: [2, 900, 8, 22, 3], corn: [4, H, 18, 58, 5], tomato: [6, 4 * H, 35, 135, 8],
  potato: [16, 1800, 13, 38, 4], strawberry: [19, 2 * H, 26, 90, 6], pumpkin: [23, 8 * H, 60, 225, 12], cane: [28, 3 * H, 30, 110, 7],
  sunflower: [35, 6 * H, 48, 180, 10], cotton: [42, 10 * H, 70, 270, 13], grape: [52, 12 * H, 85, 330, 15], lavender: [63, 5 * H, 50, 190, 11],
  coffee: [74, 16 * H, 110, 440, 19], cocoa: [85, 20 * H, 140, 560, 23],
}
// id: [nivel, edificio, entra, sale, segundos, XP]
const RECIPES = {
  egg: [4, 'gallinero', { corn: 1 }, 2, 1800, 4], flour: [6, 'molino', { wheat: 3 }, 1, 600, 5], bread: [8, 'horno', { flour: 1, egg: 1 }, 1, 1200, 8],
  milk: [17, 'establo', { wheat: 2 }, 2, H, 6], cheese: [21, 'quesería', { milk: 2 }, 1, 5400, 10], honey: [25, 'colmena', {}, 1, 4 * H, 8],
  sugar: [28, 'molino', { cane: 2 }, 1, 1800, 8], cake: [29, 'pastelería', { flour: 1, egg: 1, strawberry: 1 }, 1, 2 * H, 16],
  jam: [31, 'pastelería', { strawberry: 2, sugar: 1 }, 1, 2 * H, 20], wool: [33, 'redil', { corn: 2 }, 2, 3 * H, 10],
  oil: [36, 'prensa', { sunflower: 2 }, 1, 5400, 16], cloth: [38, 'telar', { wool: 2 }, 1, 2 * H, 16],
  pizza: [44, 'cocina', { flour: 1, tomato: 2, cheese: 1 }, 1, 3 * H, 26], shirt: [47, 'telar', { cotton: 2, cloth: 1 }, 1, 4 * H, 34],
  juice: [54, 'lagar', { grape: 3 }, 1, 4 * H, 38], soap: [65, 'jabonería', { lavender: 2, oil: 1 }, 1, 3 * H, 36],
  latte: [76, 'cafetería', { coffee: 2, milk: 1 }, 1, 4 * H, 38], chocolate: [87, 'cafetería', { cocoa: 2, sugar: 1, milk: 1 }, 1, 5 * H, 50],
}
const SELL = {
  egg: 36, flour: 80, bread: 155, milk: 32, cheese: 95, honey: 60, sugar: 255, cake: 270, jam: 520, wool: 75, oil: 440, cloth: 210,
  pizza: 560, shirt: 920, juice: 1180, soap: 1150, latte: 1120, chocolate: 1700,
}
for (const c in CROPS) SELL[c] = CROPS[c][3]
const ES = {
  radish: 'rábanos', carrot: 'zanahorias', wheat: 'trigos', corn: 'maíces', tomato: 'tomates', potato: 'papas', strawberry: 'fresas', pumpkin: 'calabazas',
  cane: 'cañas', sunflower: 'girasoles', cotton: 'algodones', grape: 'uvas', lavender: 'lavandas', coffee: 'cafés', cocoa: 'cacaos', egg: 'huevos', flour: 'harinas',
  bread: 'panes', milk: 'leches', cheese: 'quesos', honey: 'mieles', sugar: 'azúcares', cake: 'tartas', jam: 'mermeladas', wool: 'lanas', oil: 'aceites', cloth: 'telas',
  pizza: 'pizzas', shirt: 'camisas', juice: 'jugos', soap: 'jabones', latte: 'cafés con leche', chocolate: 'chocolates',
}

// Reglas de capacidad
const plots = l => l <= 10 ? [5, 8, 12, 16, 24, 32, 40, 48, 56, 64, 80][l] : Math.min(160, 80 + 2 * Math.floor((l - 10) / 2)) // +2 cada dos niveles
const queue = l => 1 + [12, 26, 45, 67].filter(x => l >= x).length      // lotes que caben en la cola de cada edificio
const sectors = l => 4 + Math.floor((l - 10) / 3.2)                      // sectores adicionales exigidos; hay 32
const orderXp = v => Math.max(10, Math.round(v / 25))

// XP de cada tramo: crece rápido al principio y se suaviza. El tramo 9 actual es 600.
const tramo = []
for (let l = 10, x = 900; l < 99; l++) { tramo[l] = Math.round(x / 50) * 50; x *= l < 20 ? 1.115 : l < 30 ? 1.09 : l < 60 ? 1.045 : 1.03 }

// Desbloqueo y misión por nivel. Los objetivos cuentan desde que se entra en el nivel, salvo sectores.
const U = {
  11: 'Regadera II (25 usos) y cosecha por arrastre', 12: 'Cola de 2 lotes por edificio', 13: 'Segundo gallinero', 14: 'Regalo diario a un amigo', 15: 'Pedidos grandes del camión',
  16: 'Papa', 17: 'Establo y leche', 18: 'Misión semanal en pareja', 19: 'Fresa', 20: 'Casa C6',
  21: 'Quesería', 22: 'Mina: la energía vuelve a tener uso', 23: 'Calabaza', 24: 'Segundo molino', 25: 'Colmena, produce si hay flores cerca',
  26: 'Cola de 3 lotes', 27: 'Álbum de colecciones', 28: 'Caña y azúcar', 29: 'Pastelería y tarta', 30: 'EL VALLE: ligas y temporadas',
  31: 'Mermelada', 32: 'Elegir oficio: panadero, ganadero o comerciante', 33: 'Redil y lana', 34: 'Regadera III (50 usos)', 35: 'Girasol',
  36: 'Prensa y aceite', 37: 'Segundo establo', 38: 'Telar y tela', 39: 'Pesca en el río (gasta energía)', 40: 'Proyecto: puente del este',
  41: 'Segundo obrero, dos obras a la vez', 42: 'Algodón', 43: 'Oficio, rango 2', 44: 'Cocina y pizza', 45: 'Cola de 4 lotes',
  46: 'Segundo horno', 47: 'Camisa', 48: 'Mercado entre amigos', 49: 'Colección del río', 50: 'Proyecto: estación de tren',
  51: 'Pedidos del tren, semanales', 52: 'Uva', 53: 'Oficio, rango 3', 54: 'Lagar y jugo', 55: 'Segunda colmena',
  56: 'Colección del huerto', 57: 'Segundo redil', 58: 'Invernadero: 24 parcelas un 20 % más rápidas', 59: 'Pedido del alcalde', 60: 'Casa C7',
  61: 'Prestigio de cultivos: maestría por especie', 62: 'Mina, segunda galería', 63: 'Lavanda', 64: 'Segundo telar', 65: 'Jabonería',
  66: 'Oficio, rango 4', 67: 'Cola de 5 lotes', 68: 'Colección textil', 69: 'Segunda pastelería', 70: 'Proyecto: puerto',
  71: 'Pedidos del barco', 72: 'Segundo oficio', 73: 'Segunda cocina', 74: 'Café', 75: 'Fuente grande y plaza',
  76: 'Cafetería', 77: 'Tercer obrero', 78: 'Segundo lagar', 79: 'Colección del puerto', 80: 'Proyecto: observatorio',
  81: 'Clima de mañana visible', 82: 'Segundo oficio, rango 2', 83: 'Segunda quesería', 84: 'Invernadero, segunda nave', 85: 'Cacao',
  86: 'Segunda prensa', 87: 'Chocolate', 88: 'Colección del café', 89: 'Segundo oficio, rango 3', 90: 'Proyecto: gran festival',
  91: 'Pedidos del festival', 92: 'Segunda jabonería', 93: 'Maestría dorada', 94: 'Segunda cafetería', 95: 'Estatua personalizada',
  96: 'Colección final', 97: 'Ambos oficios, rango 4', 98: 'Preparar la gala', 99: 'Casa C8, trofeo dorado y LIGA MAESTRA',
}
const M = {} // nivel: {id: cantidad}; "orders" y "daily" son pedidos y tareas diarias
const cycle = l => { // producto más nuevo + otro anterior + pedidos o tareas
  const known = Object.entries(RECIPES).filter(([, r]) => r[0] <= l).sort((a, b) => b[1][0] - a[1][0]).map(e => e[0])
  const crops = Object.entries(CROPS).filter(([, c]) => c[0] <= l).sort((a, b) => b[1][0] - a[1][0]).map(e => e[0])
  const step = Math.floor((l - 11) / 11)
  const made = known[l % Math.min(3, known.length)]
  return { [made]: 4 + step * 2, [crops[l % 2]]: 60 + step * 15, ...(l % 2 ? { orders: 6 + step } : { daily: 3 + Math.floor(step / 2) }) }
}
for (let l = 11; l <= 99; l++) M[l] = cycle(l)

// Cuántos edificios iguales hay, leído de los propios desbloqueos
const DOUBLE = { gallinero: 13, molino: 24, establo: 37, horno: 46, colmena: 55, redil: 57, telar: 64, pastelería: 69, cocina: 73, lagar: 78, quesería: 83, prensa: 86, jabonería: 92, cafetería: 94 }

// Perfiles: horas de conexión, parte de las parcelas que siembra y pedidos por visita
const PROFILES = {
  tranquilo: { at: [8, 21], use: 0.6, orders: 2 },
  habitual: { at: [8, 14, 21], use: 0.8, orders: 3 },
  intensivo: { at: [7, 9, 11, 13, 15, 17, 19, 21, 23], use: 1, orders: 3 },
}
const gaps = p => p.at.map((h, i) => ((p.at[(i + 1) % p.at.length] - h + 24) % 24 || 24) * H)

function day(l, p) { // XP y margen de monedas de un día
  let xp = 0, coins = 0, crops = 0
  const batches = {}
  const byBuilding = {}
  for (const [id, r] of Object.entries(RECIPES)) if (r[0] <= l) (byBuilding[r[1]] ??= []).push(id)
  for (const gap of gaps(p)) {
    const n = Math.floor(plots(l) * p.use)
    const best = Object.values(CROPS).filter(c => c[0] <= l && c[1] <= gap).sort((a, b) => b[4] - a[4])[0]
    xp += n * best[4]; coins += n * (best[3] - best[2]); crops += n
    for (const [b, ids] of Object.entries(byBuilding)) {
      const id = ids.at(-1), r = RECIPES[id]
      const k = Math.min(queue(l), gap / r[4]) * (l >= DOUBLE[b] ? 2 : 1)
      batches[id] = (batches[id] ?? 0) + k
      xp += k * r[5]
      coins += k * (SELL[id] * r[3] - Object.entries(r[2]).reduce((s, [i, q]) => s + SELL[i] * q, 0))
    }
    const value = 3 * Math.max(...Object.values(CROPS).filter(c => c[0] <= l).map(c => c[3])) // un pedido normal
    xp += p.orders * orderXp(value); coins += p.orders * value * 0.2
  }
  return { xp, coins, batches, crops }
}

// Comprobaciones de diseño
for (const [id, r] of Object.entries(RECIPES)) {
  const cost = Object.entries(r[2]).reduce((s, [i, q]) => {
    assert((CROPS[i] ?? RECIPES[i])[0] <= r[0], `${id} usa ${i} antes de tiempo`)
    return s + SELL[i] * q
  }, 0)
  assert(SELL[id] * r[3] > cost, `${id} pierde dinero`)
}
for (const [id, c] of Object.entries(CROPS)) assert(c[3] > c[2] * 2, `${id} rinde poco`)
for (let l = 11; l <= 99; l++) {
  assert(U[l], `el nivel ${l} no desbloquea nada`)
  for (const id in M[l]) assert(id === 'orders' || id === 'daily' || (CROPS[id] ?? RECIPES[id])[0] <= l, `misión ${l}: ${id} no disponible`)
  if (l < 99) assert(tramo[l] >= tramo[l - 1], `el tramo ${l} baja`)
}
assert(sectors(99) <= 32)

const MISSION = 0.12, DAILY = 0.04 // premio de misión y de cada tarea diaria, en parte del tramo
const report = {}
for (const [name, p] of Object.entries(PROFILES)) {
  let t = 0
  report[name] = []
  for (let l = 10; l < 99; l++) {
    const d = day(l, p), need = tramo[l]
    const days = need * (1 - (l > 10 ? MISSION : 0)) / (d.xp + (l > 10 ? 3 * DAILY * need : 0))
    // Días que pide la misión si cada producto se hace en paralelo. No cuenta el tiempo de reunir ingredientes.
    let mission = 0
    for (const [id, q] of Object.entries(M[l] ?? {})) {
      const visits = gaps(p)
      let perDay
      if (id === 'orders') perDay = p.orders * visits.length
      else if (id === 'daily') perDay = 3
      // Un cultivo más largo que cualquier ausencia se recoge una vez al día.
      else if (CROPS[id]) perDay = plots(l) * p.use * Math.max(1, visits.filter(g => g >= CROPS[id][1]).length)
      else { const r = RECIPES[id]; perDay = r[3] * visits.reduce((s, g) => s + Math.min(queue(l), g / r[4]), 0) * (l >= DOUBLE[r[1]] ? 2 : 1) }
      mission = Math.max(mission, q / perDay)
    }
    t += Math.max(days, mission)
    report[name].push({ l, days, mission, t, coins: d.coins, xp: d.xp })
  }
}

if (process.argv[2] === 'tabla') {
  console.log('| Nivel | XP para salir | Días* | Cultivos | Sectores | Desbloquea | Misión |\n|---:|---:|---:|---:|---:|---|---|')
  for (let l = 11; l <= 99; l++) {
    const r = report.habitual.find(r => r.l === l)
    const work = /^(Casa|Proyecto)/.test(U[l]) ? ['terminar la obra'] : []
    const goals = work.concat(Object.entries(M[l]).map(([id, q]) => id === 'orders' ? `${q} pedidos` : id === 'daily' ? `${q} tareas diarias` : `${q} ${ES[id]}`))
    console.log(`| ${l} | ${l < 99 ? tramo[l].toLocaleString('de-DE', { useGrouping: 'always' }) : '—'} | ${r ? Math.max(r.days, r.mission).toFixed(1).replace('.', ',') : '—'} | ${plots(l)} | ${sectors(l)} | ${U[l]} | ${goals.join(', ')} |`)
  }
} else {
  for (const name in report) {
    console.log(`\n${name}`)
    for (const to of [11, 15, 20, 25, 30, 40, 50, 60, 70, 80, 90, 99]) {
      const r = report[name].find(r => r.l === to - 1)
      console.log(`  llega al ${to}: día ${r.t.toFixed(0).padStart(4)} · último nivel ${Math.max(r.days, r.mission).toFixed(1)} días (XP ${r.days.toFixed(1)}, misión ${r.mission.toFixed(1)}) · ${Math.round(r.xp)} XP/día · ${Math.round(r.coins)} monedas/día`)
    }
  }
  console.log(`\nMonedas de un jugador habitual entre el 10 y el 99: ${Math.round(report.habitual.reduce((s, r) => s + r.coins * Math.max(r.days, r.mission), 0) / 1e5) / 10} millones`)
  console.log(`XP acumulada para el 99: ${tramo.reduce((s, x) => s + (x ?? 0), 2050)}`)
}
