"""Personajes V2: compone las hojas de assets/characters/v2 a partir de los maestros ilustrados.

Uso, desde la raíz y con Pillow:  python3 tools/capas_v2.py [carpeta de salida]
Maestros en docs/arte/maestros/v2: base.png (maniquí en 5 vistas), torso.png (el mismo sin brazos), una lámina por
peinado y por sombrero dibujada en verde sobre ese maniquí. Las otras tres vistas se
reflejan. Cada píxel de un material teñible lleva una clave (material, tono) que assets/characters/v2/dyes.gdshader
convierte en color; los demás son colores fijos.
"""
import math
import sys
from pathlib import Path
from PIL import Image

sys.argv, ARGS = sys.argv[:1], sys.argv[1:]
import personajes_v2 as art
from personajes_v2 import INK as LINE, STEP, around

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs/arte/maestros/v2"
OUT = Path(ARGS[0]) if ARGS else ROOT / "assets/characters/v2"
CELL, FEET = 96, (48, 86)

DYES = ["piel", "pelo", "camisa", "peto", "botas", "iris", "rubor", "cuello", "cinto"]  # el orden de avatar.gd
FIXED = {"oro": art.RAMP["oro"], "paja": art.RAMP["paja"][:4], "cinta": ["8c1818", "ba201e", "e22c26", "f65640"],
         "rosa": ["a02c58", "c83c6e", "f0789c", "ffb4c4"], "lazo": ["c8821e", "f6be28", "ffd84c", "ffe88c"],
         "gorra": ["2c6a30", "3f8f36", "62b13e", "93d15c"], "visera": ["c4a878", "e6d5b0", "fff2d5", "fff2d5"],
         "madera": ["6b3a1e", "8a4c26", "b06a34", "d59253"], "acero": ["5a6474", "8b9bab", "bdcbd6", "eef5fa"],
         "lata": ["205a7c", "2c7ba6", "3fa2cf", "8adcf0"], "agua": ["56bdec", "56bdec", "84e2ec", "dbfcff"],
         "hoja": ["287248", "3b8238", "5ca032", "a6d959"], "semilla": ["bb621d", "e09a34", "ffda69", "ffed93"],
         "cara": ["36140e", "fffaf0", "8c1c18", "c42a22", "f8705c"]}  # pupila, brillo, boca, labio y lengua
INK = ("tinta", 0)
SH, BASE, HI, AUTO = 1, 2, 3, 9


def code(key):
    mat, tone = key
    if key == INK:
        return bytes.fromhex(LINE)
    if mat in DYES:
        return bytes((DYES.index(mat) * 16 + 8, tone * 32 + 16, 255))
    return bytes.fromhex(FIXED[mat][min(tone, len(FIXED[mat]) - 1)])


# --- lectura de las láminas ----------------------------------------------------------------------
art.RAMP["_verde"] = ["003c00", "00a500", "00fa00", "afffb4"]
art.RAMP["_azul"] = ["000050", "0000a0", "0000ff", "f4f4ff"]
WEAR = {"piel": "piel", "roja": "camisa", "azul": "peto", "bota": "botas", "oro": "oro"}


def figures(name):
    im = Image.open(SRC / (name + ".png")).convert("RGB")
    boxes = art.figures(im)
    assert len(boxes) == 5, (name, boxes)
    return im, boxes


MIDDLE = []  # columna de las botas en cada vista, para alinear las demás láminas


def sheet(name):
    """Las cinco vistas del maniquí como {(x, y): (material, tono)}, con el suelo en y = 0 y centradas en las botas."""
    im, boxes = figures(name)
    back = {t: (WEAR[m], i) for m in WEAR for i, t in enumerate(art.RAMP[m])}
    out = []
    for box in boxes:
        zone = lambda r: ("bota",) if r < 8 else ("roja", "azul", "piel", "oro") if r < 29 else ("piel",)
        cells = art.reduce(im, box, STEP, zone, 0)
        middle = centre(cells)
        cells = {(x - middle, y): t for (x, y), t in cells.items()}
        art.buttons(cells, "azul")
        if len(out) < 2:  # el bolsillo, en las dos vistas que lo enseñan
            left = -4 if not out else 0
            for x in range(left - 1, left + 9):
                for y in range(-20, -13):
                    if cells.get((x, y)) in art.RAMP["azul"]:
                        cells[x, y] = art.RAMP["azul"][2]
            art.stamp(cells, art.POCKET, left, -20, {"d": art.RAMP["azul"][1], "l": art.RAMP["azul"][3]})
        out.append({p: INK if t == LINE else back[t] for p, t in cells.items()})
        MIDDLE.append(middle)
    return out


def centre(cells):
    sole = [x for x, y in cells if y == -4]
    return (min(sole) + max(sole) + 1) // 2


def moved(part, dx, dy):
    return {(x + dx, y + dy): k for (x, y), k in part.items()}


def closed(part):
    while loose := [p for p in part if sum(q in part for q in around(*p)) < 2]:
        for p in loose:
            del part[p]
    for p in [p for p in part if any(q not in part for q in around(*p))]:
        part[p] = INK
    return part


# --- piezas del cuerpo ---------------------------------------------------------------------------
def outline(part):
    return {**{q: INK for p in part for q in around(*p) if q not in part}, **part}


def dot(cx, cy, r, mat):
    return {(x, y): (mat, AUTO) for x in range(int(cx - r - 2), int(cx + r + 3)) for y in range(int(cy - r - 2), int(cy + r + 3))
            if math.hypot(x - cx, y - cy) <= r + .2}


def limb(shoulder, hand):
    """Brazo que trabaja: manga redonda, antebrazo y mano, con el mismo grosor que el brazo en reposo."""
    (sx, sy), (hx, hy) = shoulder, hand
    long = max(1, math.hypot(hx - sx, hy - sy))
    sleeve, fore = {}, {}
    for i in range(13):
        t = i / 12
        x, y = sx + (hx - sx) * t, sy + (hy - sy) * t
        if t * long <= 4:
            sleeve.update(dot(x, y, 2.9, "camisa"))
        else:
            fore.update(dot(x, y, 2, "piel"))
    return outline({**fore, **dot(hx, hy, 3, "piel")}), outline(sleeve)


def light(part):
    """Sombra a la derecha y abajo, brillo arriba a la izquierda, solo en las piezas hechas aquí."""
    edge = lambda q: part.get(q, INK) == INK
    out = {}
    for (x, y), (mat, tone) in part.items():
        if tone == AUTO:
            low, high = edge((x + 1, y)) or edge((x, y + 1)), edge((x - 1, y)) or edge((x, y - 1))
            tone = SH if low and not (high and mat == "madera") else HI if edge((x - 1, y)) and edge((x, y - 1)) else BASE
        out[x, y] = (mat, tone)
    return out


def raster(origin, degrees, shape, mat, reach=24):
    """Rellena la figura dada por shape(avance, lado) girada alrededor de la mano."""
    a = math.radians(degrees)
    ux, uy = math.cos(a), math.sin(a)
    part = {}
    for x in range(int(origin[0]) - reach, int(origin[0]) + reach + 1):
        for y in range(int(origin[1]) - reach, int(origin[1]) + reach + 1):
            dx, dy = x - origin[0], y - origin[1]
            if shape(dx * ux + dy * uy, dy * ux - dx * uy):
                part[x, y] = (mat, AUTO)
    return part


BLADES = {
    "chop": lambda f, s: -1.6 <= s <= 7 and abs(f - 14.5) <= 2 + max(0, s) * .38,
    "mine": lambda f, s: abs(s) <= 9 and abs(f - 16.5 + s * s / 17) <= 1.5 - abs(s) * .05,
    "dig": lambda f, s: -1.5 <= s <= 7 and abs(f - 16.5) <= 1.3 or 5 <= s <= 7.2 and 11.5 <= f <= 17.6,
}


def tool(kind, hand, degrees):
    return [light(outline(raster(hand, degrees, lambda f, s: -5 <= f <= 17 and abs(s) <= .9, "madera"))),
            light(outline(raster(hand, degrees, BLADES[kind], "acero")))]


CAN = """
....wwwww.......
...w.....w...www
..w.......w.wwww
.wwwwwwwwwwwwww.
.wwwwwwwwwwwww..
.wwwwwwwwwwww...
.wwwwwwwwwww....
.wwwwwwwwww.....
.wwwwwwwwww.....
..wwwwwwww......"""


def can(hand, tilt):
    x0, y0 = round(hand[0]) - 5, round(hand[1])
    return light(outline({(x0 + i, y0 + j + (tilt if i > 9 else tilt // 2 if i > 4 else 0)): ("lata", AUTO)
                          for j, line in enumerate(CAN.strip("\n").split("\n")) for i, c in enumerate(line) if c == "w"}))


# --- poses ---------------------------------------------------------------------------------------
FRAMES = {"idle": 4, "walk": 8, "chop": 6, "mine": 6, "dig": 6, "sow": 5, "pick": 5, "water": 8, "wave": 6}
BOB = {"idle": [0, 0, 1, 1], "walk": [1, 0, 0, 0, 1, 0, 0, 0], "chop": [0, 0, 0, 1, 2, 1], "mine": [0, 0, 0, 1, 2, 1],
       "dig": [0, 0, 0, 1, 2, 1], "sow": [0, 1, 1, 1, 0], "pick": [0, 2, 3, 2, 0], "water": [0, 0, 0, 1, 1, 1, 0, 0], "wave": [0] * 6}
# Por vista: hombro y mano en reposo del brazo izquierdo y del derecho de la pantalla.
REST = [(((-9, -24), (-12, -17)), ((9, -24), (11, -17))), (((-9, -24), (-12, -17)), ((7, -24), (10, -17))),
        (((-2, -24), (-2, -17)), ((-1, -24), (0, -17))), (((-8, -24), (-11, -17)), ((5, -24), (6, -17))),
        (((-9, -24), (-12, -17)), ((9, -24), (11, -17)))]
# Mano que trabaja, arriba y abajo.
WORK = [((16, -30), (15, -15)), ((17, -30), (17, -15)), ((12, -30), (13, -15)), ((15, -29), (14, -15)), ((17, -28), (16, -15))]
SPLIT = [(-1, 0), (-1, -1), None, (-5, -5), (-1, 0)]  # última columna de la pierna izquierda y primera de la derecha
CUT = [(-8, 8), (-8, 8), (-6, 2), (-9, 2), (-8, 8)]  # hasta dónde llegan los brazos dibujados


def arm_of(view, side):
    """Recorta de la lámina un brazo en reposo."""
    base, (left, right) = BODY[view], CUT[view]
    out = {}
    for y in range(-28, -12):
        row = sorted(x for x, r in base if r == y)
        row = [x for x in row if left <= x <= right] if view == 2 else row if side == 0 else row[::-1]
        started = False
        for x in row:
            k = base[x, y]
            if view != 2 and (x > left if side == 0 else x < right) or k[0] in ("peto", "oro"):
                if view == 2 and not started:
                    continue
                break
            out[x, y] = k
            started = True
    return closed(out)


def leg_of(view, side):
    base = BODY[view]
    if view == 2:
        out = {p: k for p, k in base.items() if p[1] >= -13 and (p[1] < -8 and -4 <= p[0] <= 4 or p[1] >= -8 and p[0] >= -6)}
    else:
        a, b = SPLIT[view]
        out = {p: k for p, k in base.items() if p[1] >= -13 and (p[0] <= a if side == 0 else p[0] >= b) and k[0] in ("tinta", "peto", "botas")}
    return closed(out)


def darker(part):
    return {p: (m, max(0, t - 1)) if m != "tinta" else INK for p, (m, t) in part.items()}


def mix(a, b, t):
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def compose(action, frame, view):
    """Piezas de atrás hacia delante: las que van bajo la cabeza y las que van delante de ella."""
    side, back = view == 2, view > 2
    bob = BOB[action][frame]
    down = lambda part: moved(part, 0, bob)
    trunk = {p: k for p, k in TORSO[view].items() if -30 <= p[1] < (-8 if action != "walk" else -10)}
    skull = {p: k for p, k in BODY[view].items() if p[1] < -28}
    still = [ARMS[view][0], ARMS[view][1]]
    shoulders, hands = [REST[view][i][0] for i in (0, 1)], [REST[view][i][1] for i in (0, 1)]
    legs = [LEGS[view][0], LEGS[view][1]]
    if action == "walk":
        turn = frame * math.pi / 4
        gait = [(math.sin(turn), max(0, math.cos(turn))), (-math.sin(turn), max(0, -math.cos(turn)))]
        run, drop = [(0, 1.6), (1.4, 1.3), (4.5, 0), (0, -1.6), (0, -1.6)][view]
        lift = [round(2.4 * up - min(0, drop * fwd)) for fwd, up in gait]
        ground = min(lift)
        for i, (fwd, up) in enumerate(gait):
            legs[i] = moved(LEGS[view][i], round(run * fwd), -(lift[i] - ground))
            swing = -fwd
            if side:
                still[i] = None
                hands[i] = (hands[i][0] + swing * 6, hands[i][1] - abs(swing) * 1.5)
            else:
                still[i] = moved(ARMS[view][i], round(swing * (0.8 if view in (1, 3) else 0)), round(swing * (1.3 if not back else -1.3)))
        parts = [[down(light(p)) for p in limb(shoulders[i], hands[i])] for i in (0, 1)] if side else None
        if side:
            return [*map(darker, parts[1]), darker(legs[1]), legs[0], down(trunk), *parts[0], down(skull)], []
        order = [legs[1], legs[0]] if gait[0][0] > 0 else [legs[0], legs[1]]
        return [*order, down(trunk), down(still[0]), down(still[1]), down(skull)], []
    if action == "idle":
        if side:
            return [*legs[:1], down(trunk), down(still[0]), down(skull)], []
        return [*legs, down(trunk), down(still[0]), down(still[1]), down(skull)], []

    prop, fall, both = [], {}, False
    if action in BLADES:
        up = [0.55, 0.85, 1, 0.35, 0, 0.1][frame]
        hold = mix(WORK[view][1], WORK[view][0], up)
        angle = {"chop": 38, "mine": 42, "dig": 52}[action] - 128 * up
        prop = tool(action, hold, angle)
        hands[1] = hold
        both = side
        a = math.radians(angle)
        hands[0] = (hold[0] - 4 * math.cos(a) - 1, hold[1] - 4 * math.sin(a) + 1)
    elif action == "water":
        hands[1] = (WORK[view][1][0] - 2, WORK[view][1][1] - 5)
        prop = [can(hands[1], [0, 0, 2, 3, 3, 3, 1, 0][frame])]
        if frame in (3, 4, 5):
            x, y = round(hands[1][0]) + 11, round(hands[1][1]) + 6 + (frame - 3) * 2
            for i, (dx, dy) in enumerate(((0, 0), (2, 4), (-2, 6), (1, 9))):
                for q in ((0, 0), (0, 1), (1, 0), (1, 1)):
                    if y + dy + q[1] < 0:
                        fall[x + dx + q[0], y + dy + q[1]] = ("agua", BASE if i % 2 else HI)
    elif action == "sow":
        hands[1] = mix(hands[1], (WORK[view][1][0] + 1, WORK[view][1][1] - 3), [0, 0.6, 1, 0.7, 0.2][frame])
        if frame in (2, 3):
            for dx, dy in ((1, 6), (5, 7), (3, 11)):
                x, y = round(hands[1][0]) + dx, min(-3, round(hands[1][1]) + dy + (frame - 2) * 3)
                fall.update({(x + a, y + b): ("semilla", BASE if a or b else HI) for a in (0, 1) for b in (0, 1)})
    elif action == "pick":
        reach = (WORK[view][1][0], -9) if frame < 3 else (WORK[view][1][0] + 1, -22)
        hands[1] = mix(hands[1], reach, [0, 0.8, 1, 0.8, 0.5][frame])
        if frame > 1:
            x, y = round(hands[1][0]), round(hands[1][1])
            leaf = {(x + i, y - 7 + j): ("hoja", AUTO) for i, j in ((-3, 0), (-2, 0), (-2, 1), (-1, 1), (-1, 2), (0, -2), (0, -1), (0, 0), (0, 1), (0, 2), (0, 3),
                                                                     (1, 1), (1, 2), (2, 0), (2, 1), (3, 0), (-1, 3), (1, 3))}
            prop = [light(outline(leaf))]
    elif action == "wave":
        out = [(17, -33), (18, -33), (13, -33), (16, -33), (17, -33)][view]
        hands[1] = mix(hands[1], (out[0] + [0, 0, 1, -1, 1, 0][frame], out[1]), [0, 0.7, 1, 1, 1, 0.5][frame])
    arms = [[down(light(p)) for p in limb(shoulders[i], hands[i])] for i in (0, 1)]
    prop = [down(p) for p in prop]
    rest = [] if both else [down(still[0])]
    hand, sleeve = arms[1]
    front = [sleeve, *prop, hand, fall]
    if both:
        front = [sleeve, *prop, hand, arms[0][1], arms[0][0]] if not side else [arms[0][1], *prop, hand, arms[0][0]]
    if side and not both:
        rest = []
    legs = legs[:1] if side else legs
    if back:  # de espaldas trabaja delante del cuerpo: queda detrás del dibujo
        return [*prop, hand, sleeve, *legs, down(trunk), *rest, down(skull), fall], []
    return [*legs, down(trunk), *rest, down(skull)], front


# 0 = E, 1 = SE, 2 = S, 3 = SO, 4 = O, 5 = NO, 6 = N, 7 = NE  ->  vista y reflejo
DIRS = [(2, False), (1, False), (0, False), (1, True), (2, True), (3, True), (4, False), (3, False)]


def flat(parts, flip=False):
    out = {}
    for part in parts:
        out.update(part)
    return {(-x, y): k for (x, y), k in out.items()} if flip else out


def put(image, cells, col, row):
    for (x, y), k in cells.items():
        x, y = FEET[0] + x, FEET[1] + y
        assert 0 <= x < CELL and 0 <= y < CELL, ("fuera de la celda", col, row, x, y)
        image.putpixel((col * CELL + x, row * CELL + y), tuple(code(k)) + (255,))


def save(image, name):
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / (name + ".png"), optimize=True)


def bodies():
    """Una hoja por acción: filas 0 a 7, el cuerpo; filas 8 a 15, el brazo y la herramienta que van delante de la cabeza."""
    for action, count in FRAMES.items():
        image = Image.new("RGBA", (CELL * count, CELL * 16))
        for row, (view, flip) in enumerate(DIRS):
            for frame in range(count):
                for half, parts in enumerate(compose(action, frame, view)):
                    put(image, flat(parts, flip), frame, row + 8 * half)
        save(image, action)


# --- cabeza: peinados, sombreros y cara -----------------------------------------------------------
HAIR = ["corto", "rizado", "melena", "despeinado", "coleta", "tazon", "trenzas", "afro"]
HATS = {"paja": ("paja", "cinta"), "gorra": ("gorra", "visera"), "flor": ("paja", "rosa")}


NEAR = [(i, j) for i in range(-2, 3) for j in range(-2, 3)]


def groups(cells, steps=((1, 0), (-1, 0), (0, 1), (0, -1))):
    """Manchas de píxeles que se tocan."""
    left = set(cells)
    while left:
        group, stack = [], [left.pop()]
        while stack:
            x, y = stack.pop()
            group.append((x, y))
            for i, j in steps:
                if (x + i, y + j) in left:
                    left.remove((x + i, y + j))
                    stack.append((x + i, y + j))
        yield group


def layer(im, middle, bottom, step, main, second, scale=1, ground=0):
    """Lo pintado de verde y azul en una lámina, en la misma rejilla que el maniquí. En el retrato, scale vale 2."""
    reach = 22 * scale
    grid = (middle - reach * step, bottom - int(bottom / step) * step, middle + reach * step, bottom)
    cells = art.reduce(im, grid, step, lambda r: ("_verde", "_azul", "piel", "roja", "azul", "bota", "oro"), ground)
    keys = {t: (m, i) for m, ramp in ((main, "_verde"), (second, "_azul")) for i, t in enumerate(art.RAMP[ramp])}
    got = {p: keys[t] for p, t in cells.items() if t in keys}
    # Solo las manchas de esta figura: fuera quedan las motas y lo que asoma de la vecina.
    keep = {}
    for group in groups(got, NEAR):
        if len(group) >= 12 * scale ** 2 and abs(sum(x for x, _ in group) / len(group)) < 17 * scale:
            keep.update({p: got[p] for p in group})
    # Las líneas oscuras interiores y los huecos pequeños son del propio material; en un sombrero visto de frente, todos.
    line = {p for p, t in cells.items() if t == LINE}
    for _ in range(3):
        for p in [p for p in line if p not in keep and sum(q in keep for q in around(*p)) > 1]:
            keep[p] = (main, 0)
    xs, ys = [x for x, _ in keep], [y for _, y in keep]
    empty = {(x, y) for x in range(min(xs) - 1, max(xs) + 2) for y in range(min(ys) - 1, max(ys) + 2)} - set(keep)
    for group in groups(empty):
        if len(group) <= 12 * scale ** 2 or scale == 2 and main != "pelo" and (min(xs) - 1, min(ys) - 1) not in group:
            tones = [keep[q] for p in group for q in around(*p) if q in keep and keep[q][1]]
            keep.update({p: max(set(tones), key=tones.count, default=(main, SH)) for p in group})
    return closed(keep)


def cover(hair, skull, top, scale=1):
    """Tapa el filo de cráneo que asoma por fuera del cabello, por encima de `top`."""
    for y in {y for _, y in hair if y < top}:
        row, bald = [x for x, r in hair if r == y], [x for x, r in skull if r == y]
        if bald:
            hair.update({(x, y): ("pelo", SH) for x in bald if x < min(row) and min(row) - min(bald) < 4 * scale or x > max(row) and max(bald) - max(row) < 4 * scale})
    return closed(hair)


def under(hair, hat, scale):
    """Cabello visible bajo un sombrero: nada por encima del ala."""
    low = {}
    for x, y in hat:
        low[x] = max(low.get(x, -999), y)
    side = max(low.values())
    seen = {(x, y): k for (x, y), k in hair.items() if y > low.get(x, side)}
    least = 30 * scale ** 2  # un mechón suelto por fuera del ala parece una mancha
    return closed({p: seen[p] for group in groups(seen) if len(group) >= least or all(min(low) <= x <= max(low) for x, _ in group) for p in group})


def stack(hair, hats, scale=1):
    """Columnas de head.png y bust.png: peinados, sombreros y cada peinado bajo cada sombrero."""
    return hair + hats + [under(h, hat, scale) for hat in hats for h in hair]


def heads():
    im, boxes = figures("base")
    def read(name, main, second):
        page = Image.open(SRC / (name + ".png")).convert("RGB")
        assert abs(page.width - im.width) < 4 and page.height == im.height, name
        return [moved(layer(page, (b[0] + b[2]) / 2, b[3], (b[3] - b[1]) / round((b[3] - b[1]) / STEP), main, second), -MIDDLE[v], 0) for v, b in enumerate(boxes)]
    hair = [[cover(h, SKULLS[v], -45) for v, h in enumerate(read("pelo_" + n, "pelo", "lazo"))] for n in HAIR]
    hats = [read("gorro_" + n, *mats) for n, mats in HATS.items()]
    views = [stack([h[v] for h in hair], [h[v] for h in hats]) for v in range(5)]
    image = Image.new("RGBA", (CELL * len(views[0]), CELL * 8))
    for row, (view, flip) in enumerate(DIRS):
        for col, cells in enumerate(views[view]):
            put(image, flat([cells], flip), col, row)
    save(image, "head")


KEYS = {"#": ("cara", 0), "W": ("cara", 1), "M": ("cara", 2), "R": ("cara", 3), "T": ("cara", 4), "i": ("iris", 0), "-": INK, "o": ("rubor", 0)}
GLAD = ["....", "....", ".##.", "#..#", "....", "...."]
SMALL, OPEN = ["......", "M....M", ".MMMM."], ["MMMMMM", "MRRRRM", ".MTTM.", "..MM.."]
SHIFT = [(1, -2), (-1, -2), (-1, -2)]


def face():
    """face.png: mejillas, ojos (abiertos, risueños, con pestañas, cerrados) y boca (sonrisa, pequeña, abierta). Filas E, SE, S, SO y O."""
    image = Image.new("RGBA", (CELL * 8, CELL * 5))
    for row, (view, flip) in enumerate(DIRS[:5]):
        name = art.VIEWS[view]
        eyes, (mx, smile), cheeks, _ = art.FACE[name]
        dx, dy = SHIFT[view]
        def draw(col, stamps):
            cells = {}
            for lines, x, y in stamps:
                art.stamp(cells, lines, x + dx, y + dy, KEYS)
            if flip:  # el brillo del ojo no se refleja: la luz viene siempre de la izquierda
                cells = {(-x, y): k for (x, y), k in cells.items()}
            put(image, cells, col, row)
        draw(0, [(["o" * w] * 2, x, -34) for x, w in cheeks])
        full, thin = art.EYE, art.SIDE_EYE
        if flip:
            full = [r if "W" not in r else "##W#" for r in full]
        draw(1, [(full if w == 4 else thin, x, -40) for x, w in eyes])
        draw(2, [(GLAD if w == 4 else ["...", "...", ".#.", "#.#", "...", "..."], x, -40) for x, w in eyes])
        lash = [(["-"], x - 1 if x < 0 or view == 2 else x + w, -39) for x, w in eyes]
        draw(3, [(full if w == 4 else thin, x, -40) for x, w in eyes] + lash)
        draw(4, [(["#" * w], x, -36) for x, w in eyes])
        side = view == 2
        draw(5, [(smile, mx, -33)])
        draw(6, [([".MM"] if side else SMALL, mx, -33)])
        draw(7, [(["..M", "MMM", "MRM", ".MM"] if side else OPEN, mx, -33)])
    save(image, "face")


# --- retrato: la vista de frente al doble de detalle, y sus expresiones ----------------------------
OPENED = ["..####..", ".######.", ".#WWW##.", "##WWW###", "##WWW###", "########", "#####W##", "##iiii##", "#iiiiii#", ".#iiii#.", "..####.."]
WIDE = ["..####..", ".######.", "##WWW###", "#WWWW###", "#WWWW###", "#WWW####", "#####WW#", "##iiiWW#", "#iiiiii#", ".#iiii#.", "..####.."]
TIRED = ["........"] * 4 + ["########", "########", "##W#####", "##iiii##", "#iiiiii#", ".#iiii#.", "..####.."]
SHUT = ["........"] * 4 + ["..####..", ".######.", "##....##", "#......#"] + ["........"] * 3
CALM = ["........"] * 5 + ["#......#", "##....##", ".######.", "..####.."] + ["........"] * 2
SMILE = ["M............M", "MM..........MM", ".MMMMMMMMMMMM.", "..MMTTTTTTMM..", "....MMMMMM....", ".............."]
LAUGH = ["MMMMMMMMMMMMMM", ".MRRRRRRRRRRM.", ".MRRRRRRRRRRM.", "..MRTTTTTTRM..", "...MTTTTTTM...", "....MMMMMM...."]
SOFT = ["..............", "..MM......MM..", "...MMMMMMMM...", "....MMMMMM....", "..............", ".............."]
ROUND = ["......MM......", "....MMMMMM....", "....MRRRRM....", "....MRTTRM....", "....MTTTTM....", ".....MMMM....."]
FLAT = ["..............", "..............", "....MMMMMM....", "....MMMMMM....", "..............", ".............."]
YAWN = ["..............", ".....MMMM.....", "....MRRRRM....", "....MRTTRM....", ".....MMMM.....", ".............."]
NONE, UP, DOWN, SAD = [], ["...---..", ".--...-."], [".--.....", "...---.."], ["....---.", ".---...."]
# nombre: cejas (alto y dibujo, el del ojo derecho es su reflejo), ojos y boca
MOODS = {"tranquila": (0, NONE, OPENED, SMILE), "felicidad": (39, UP, OPENED, LAUGH), "risa": (42, UP, SHUT, LAUGH),
         "sorpresa": (38, UP, WIDE, ROUND), "concentracion": (42, DOWN, OPENED, FLAT), "cansancio": (43, SAD, TIRED, FLAT),
         "orgullo": (41, UP, CALM, SOFT), "sueno": (43, SAD, CALM, YAWN)}
LEFT, RIGHT, SIGHT, LIPS = 35, 57, 44, (43, 58)


def portraits():
    im, boxes = figures("base")
    middle, bottom = (boxes[0][0] + boxes[0][2]) / 2, boxes[0][3]
    step = (boxes[0][3] - boxes[0][1]) / round((boxes[0][3] - boxes[0][1]) / STEP) / 2
    ground = 127  # fila del suelo, muy por debajo del borde del busto
    dx = -MIDDLE[0] * 2 + CELL // 2
    trim = lambda part: {(x + dx, y): k for (x, y), k in part.items() if 0 <= x + dx < CELL and 0 <= y < CELL}
    flush = lambda part: moved(part, -FEET[0], -FEET[1])
    back = {t: (WEAR[m], i) for m in WEAR for i, t in enumerate(art.RAMP[m])}
    grid = (middle - 40 * step, bottom - int(bottom / step) * step, middle + 40 * step, bottom)
    body = art.reduce(im, grid, step, lambda r: ("roja", "azul", "piel", "oro") if r < 57 else ("piel",), ground)
    body = {p: INK if t == LINE else back[t] for p, t in body.items()}
    for mat in ("piel", "oro"):  # motas de la lámina sobre los tirantes
        for group in groups(p for p, k in body.items() if k[0] == mat and p[1] > ground - 58):
            if len(group) < 9:
                body.update({p: ("peto", BASE) for p in group})
    skull = {p for p in body if p[1] < ground - 60}
    body.update({(x, y): ("cuello", k[1]) for (x, y), k in body.items() if k[0] == "camisa" and y < 77 and abs(x + dx - CELL // 2 - 1) < 9})
    def read(name, main, second):
        return layer(Image.open(SRC / (name + ".png")).convert("RGB"), middle, bottom, step, main, second, 2, ground)
    hair = [cover(read("pelo_" + n, "pelo", "lazo"), skull, ground - 90, 2) for n in HAIR]
    hats = [read("gorro_" + n, *mats) for n, mats in HATS.items()]
    columns = stack(hair, hats, 2) + [body]
    image = Image.new("RGBA", (CELL * len(columns), CELL))
    for col, cells in enumerate(columns):
        put(image, flush(trim(cells)), col, 0)
    save(image, "bust")

    image = Image.new("RGBA", (CELL * len(MOODS), CELL * 3))
    for col, (name, (top, brow, eye, mouth)) in enumerate(MOODS.items()):
        assert len(eye) == 11 and len(mouth) == 6, name
        cells = {}
        for x in (LEFT, RIGHT):
            art.stamp(cells, eye, x, SIGHT, KEYS)
            art.stamp(cells, [line if x == LEFT else line[::-1] for line in brow], x, top, KEYS)
        if name == "cansancio":
            art.stamp(cells, [".a.", ".a.", "aAa", "aaa", ".a."], 72, 40, {"a": ("agua", 2), "A": ("agua", 3)})
        put(image, flush(cells), col, 0)
        lips = {}
        art.stamp(lips, mouth, *LIPS, KEYS)
        put(image, flush(lips), col, 1)
    cells = {}  # pestañas y mejillas
    for x, side in ((LEFT - 3, 1), (RIGHT + 8, -1)):
        art.stamp(cells, [line[::side] for line in ("-..", ".--", "...", "-..", ".--")], x, SIGHT + 1, KEYS)
    put(image, flush(cells), 0, 2)
    cells = {}
    for x in (LEFT - 5, RIGHT + 6):
        art.stamp(cells, [".oooooo.", "oooooooo", "oooooooo", ".oooooo."], x, 57, KEYS)
    put(image, flush(cells), 1, 2)
    save(image, "faces")


if __name__ == "__main__":
    BODY, TORSO = sheet("base"), sheet("torso")
    for v, trunk in enumerate(TORSO):  # el pañuelo y el cinturón son zonas de la propia ropa
        for (x, y), k in trunk.items():
            if k[0] == "camisa" and (-31 < y < -26 or v == 0 and y < -24 and -4 < x < 6):
                trunk[x, y] = ("cuello", k[1])
            elif k[0] == "peto" and y in (-15, -14):
                trunk[x, y] = ("cinto", k[1])
    ARMS = [[arm_of(v, 0), arm_of(v, 1)] for v in range(5)]
    LEGS = [[leg_of(v, 0), leg_of(v, 1)] for v in range(5)]
    SKULLS = [{p for p in b if p[1] < -30} for b in BODY]
    bodies()
    heads()
    face()
    portraits()
