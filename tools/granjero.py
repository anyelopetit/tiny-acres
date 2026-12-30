"""Granjero B: compone las hojas de assets/characters a partir de los maestros ilustrados.

Uso, desde la raíz y con Pillow:  python3 tools/granjero.py [carpeta de salida]
Maestros en docs/arte/maestros/granjero: base.png (cuerpo calvo en 5 vistas) y una lámina por peinado o
sombrero dibujada encima de esa base. La cabeza, el cabello y los sombreros se leen de las láminas. El tronco
está retocado a mano en TORSO. Las otras tres vistas se reflejan y la luz se recalcula después.
Los colores de salida son las claves que tiñe assets/characters/dyes.gdshader.
"""
import math
import sys
from collections import Counter
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs/arte/maestros/granjero"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets/characters"

# Rejilla de las láminas: píxeles de origen por celda, coronilla y centro de cada figura.
CELL, TOP, CENTERS = 510 / 43, 107, [230, 656, 1084, 1503, 1942]
TOPROW = 11  # fila de la coronilla en la celda de 64 × 64; los pies acaban en la 53
BUST = 5  # sexta vista: el retrato, en docs/arte/maestros/retrato

# material -> contorno, sombra, base, brillo. Claves del sombreador salvo los colores fijos.
RAMP = {
    "skin": ("7a4226", "e29c68", "ffbf84", "ffe0b2"), "hair": ("4f2614", "7d3e20", "a85932", "cf7c4e"),
    "shirt": ("6b1d18", "a33020", "d84932", "f07058"), "pants": ("173a5e", "26649c", "3a90d2", "63b2ec"),
    "boots": ("33170f", "4a2318", "6e3829", "965540"), "button": ("173a5e", "f0d9a8", "fff2d5", "fff2d5"),
    "straw": ("814420", "d8852b", "ffc445", "ffed93"), "band": ("6b2016", "a8321f", "d94a31", "d94a31"),
    "cap": ("204539", "4d7c22", "73ad32", "99cf52"), "cream": ("204539", "e6d5b0", "fff2d5", "fff2d5"),
    "wood": ("542d1b", "743d22", "99552d", "d59253"), "steel": ("3c3346", "7f93a3", "bdcbd6", "eef5fa"),
    "can": ("233953", "275b7c", "348dbc", "84e2ec"), "water": ("56bdec", "56bdec", "84e2ec", "dbfcff"),
    "leaf": ("204539", "287248", "4d8b28", "a6d959"), "seed": ("814420", "bb621d", "ffda69", "ffed93"),
}
INK, SH, BASE, HI = range(4)

# --- lectura de las láminas -------------------------------------------------------------------
BODY = {"bg": (236, 236, 236), "skin": (255, 218, 182), "x1": (238, 60, 38), "x2": (20, 126, 200),
        "x3": (84, 170, 232), "x4": (184, 100, 52), "ink": (84, 28, 14), "x5": (24, 54, 92)}
HAIR = {("hair", INK): (0, 60, 0), ("hair", SH): (0, 165, 0), ("hair", BASE): (0, 250, 0), ("hair", HI): (175, 255, 180)}
CAP = {("cap", INK): (24, 58, 38), ("cap", SH): (70, 112, 30), ("cap", BASE): (115, 173, 50),
       ("cap", HI): (153, 207, 82), ("cream", BASE): (255, 238, 198)}
STRAW = {("straw", SH): (222, 140, 40), ("straw", BASE): (255, 200, 72), ("straw", HI): (255, 237, 150),
         ("band", BASE): (222, 70, 48), ("band", SH): (170, 45, 28), ("edge", INK): (84, 28, 14)}


def read(name, colors, view):
    """Tono mayoritario de cada celda, sin mezclar colores."""
    im = Image.open((SRC.parent / "retrato" if view == BUST else SRC) / (name + ".png")).convert("RGB")
    cell, left, top = (21.4, 624.5 - 32 * 21.4, im.height - 64 * 21.4) if view == BUST else (
        CELL, CENTERS[view] - 32 * CELL, TOP - TOPROW * CELL)
    keys = list(colors)
    flat = [c for k in keys for c in colors[k]]
    pal = Image.new("P", (1, 1))
    pal.putpalette(flat + list(colors[keys[0]]) * (256 - len(keys)))
    cells = {}
    for y in range(64):
        for x in range(64) if view == BUST else range(16, 48):
            a, b = left + x * cell, top + y * cell
            if a < 0 or b < 0 or a + cell > im.width + 1 or b + cell > im.height + 1:
                continue
            part = im.crop((round(a), round(b), round(a + cell), round(b + cell))).quantize(palette=pal, dither=0)
            cells[x, y] = keys[min(Counter(part.getdata()).most_common(1)[0][0], len(keys) - 1)]
    return cells


def near(p):
    x, y = p
    return ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))


def prune(layer):
    """Quita los píxeles salientes: los que solo tocan a otro."""
    while True:
        loose = [p for p in layer if sum(q in layer for q in near(p)) < 2]
        if not loose:
            return layer
        for p in loose:
            del layer[p]


def piece(name, colors, view):
    # La cinta del sombrero y la camisa comparten rojo: en esa lámina manda la cinta.
    body = {k: c for k, c in BODY.items() if k != "x1" or name != "paja"}
    got = read(name, {**body, **colors}, view)
    layer = {p: k for p, k in got.items() if isinstance(k, tuple) and k[0] != "edge" and p[1] < (40 if view != BUST else 56)}
    # Solo la mancha principal: descarta celdas sueltas de otro material con un color parecido.
    seen, best = set(), []
    for start in layer:
        if start in seen:
            continue
        group, stack = [], [start]
        seen.add(start)
        while stack:
            x, y = stack.pop()
            group.append((x, y))
            for q in [(x + i, y + j) for i in range(-2, 3) for j in range(-2, 3)]:
                if q in layer and q not in seen:
                    seen.add(q)
                    stack.append(q)
        best = max(best, group, key=len)
    layer = {p: layer[p] for p in best}
    if ("edge", INK) in colors:
        rim = {}
        for p, k in got.items():
            touch = [layer[q][0] for q in near(p) if q in layer]
            if k in (("edge", INK), "ink") and touch:
                rim[p] = (touch[0], INK)
        layer = {**rim, **layer}
    # Cierra el contorno donde la lámina deja un relleno al aire.
    for p, k in list(layer.items()):
        if k[1] != INK and any(q not in layer for q in near(p)):
            layer[p] = (k[0], INK)
    return prune(layer)


def head(view):
    """Cabeza calva con orejas: relleno y líneas interiores de la lámina, sin el cuello."""
    got = read("base", BODY, view)
    return {p: ("skin", INK if k == "ink" else BASE) for p, k in got.items()
            if k in ("skin", "ink") and TOPROW <= p[1] <= 34}


# --- tronco, retocado a mano: desde x = 24, filas 35 a 48 -------------------------
# r camisa, b peto, p bolsillo, c botón, N costura. El contorno exterior se añade solo.
TORSO = ["""
...bbNrrrrNbb...
..rbbNrrrrNbbr..
..rbbNrrrrNbbr..
..rbbNNNNNNbbr..
.rrccbbbbbbccrr.
.rrccbbbbbbccrr.
.rbbbbbbbbbbbbr.
.bbbppppppppbbb.
.bbbppppppppbbb.
.bbbbppppppbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbNNbbbbbb.
.bbbbb....bbbbb.""", """
....rrNbbNrrrNbr..
....rrNbbNrrrNbr..
....rrNbbNrrrNbr..
...rrrNbbNNNNNbr..
...rrrrccbbbbccr..
...rrrrccbbbbccr..
..bbbbbbbbbbbbbb..
..bbbbbbppppppbb..
..bbbbbbppppppbb..
..bbbbbbppppppbb..
..bbbbbbbbbbbbbb..
..bbbbbbbbbbbbbb..
..bbbbbbbbNbbbbb..
...bbbbbbNNbbbb...""", """
....rrrrrbb.....
....rrrrrrbb....
...rrrrrrrbb....
...brrrrrrrbb...
..bbrrrrrrbcc...
..bbbbbbbbbcc...
..bbbbbbbbbbp...
.bbbbbbbbbbpp...
.bbbbbbbbbbpp...
.bbbbbbbbbbpp...
.bbbbbbbbbbbb...
.bbbbbbbbbbb....
...bbbbbbbbb....
....bbbbbbb.....""", """
...NbNrrNbbNrr..
...NbNrrNbbNrr..
..rrNbNNbbNrrr..
..rrrNbbbNrrrr..
..rrrNbbNrrrrr..
..rrNbbbbNrrrr..
..rNbbbbbbNrrr..
.rNbbbbbbbbNNr..
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbNNbbbbbbb.
..bbbbNNbbbbbb..""", """
..rNbbNrrNbbNr..
..rNbbNrrNbbNr..
..rrNbbNNbbNrr..
.rrrrNbbbbNrrrr.
.rrrrNbbbbNrrrr.
.rrrNbbbbbbNrrr.
.rrNbbbbbbbbNrr.
.rNbbbbbbbbbbNr.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbbbbbbbbb.
.bbbbbbNNbbbbbb.
.bbbbb....bbbbb."""]
CODE = {"r": ("shirt", BASE), "b": ("pants", BASE), "p": ("pants", HI), "c": ("button", BASE), "N": ("pants", INK)}


def rows(text, x0, y0):
    return {(x0 + i, y0 + j): CODE[c] for j, line in enumerate(text.strip("\n").split("\n")) for i, c in enumerate(line) if c in CODE}


def outline(part):
    """Contorno de un píxel con el tono oscuro del material que toca."""
    edge = {}
    for p, k in part.items():
        for q in near(p):
            if q not in part:
                edge.setdefault(q, (k[0], INK))
    return {**edge, **part}


def boot(x, w, lift=0):
    part = {(x + i, 50 + j): ("boots", BASE) for j in range(3) for i in range(w) if j or 0 < i < w - 1}
    return outline({(a, b - lift): k for (a, b), k in part.items()})


def dot(cx, cy, r, mat):
    return {(x, y): (mat, BASE) for x in range(int(cx - r - 1), int(cx + r + 2)) for y in range(int(cy - r - 1), int(cy + r + 2))
            if (x - cx) ** 2 + (y - cy) ** 2 <= (r + 0.25) ** 2}


def arm(shoulder, hand):
    (sx, sy), (hx, hy) = shoulder, hand
    long = math.hypot(hx - sx, hy - sy)
    sleeve, fore = {}, {}
    for i in range(9):
        t = i / 8
        x, y = sx + (hx - sx) * t, sy + (hy - sy) * t
        if t * long <= 3.2:
            sleeve.update(dot(x, y, 2, "shirt"))
        elif long > 7:
            fore.update(dot(x, y, 1.2, "skin"))
    return [outline(sleeve), outline({**fore, **dot(hx, hy, 2.3, "skin")})]


# --- herramientas -----------------------------------------------------------------------------
def tool(kind, hand, degrees):
    """Mango desde la mano y cabeza al final, con el ángulo medido desde la horizontal (negativo, hacia arriba)."""
    a = math.radians(degrees)
    ux, uy = math.cos(a), math.sin(a)
    at = lambda f, s: (round(hand[0] + ux * f - uy * s), round(hand[1] + uy * f + ux * s))
    grip = {}
    for i in range(-8, 27):
        for s in (-0.5, 0.5):
            grip[at(i / 2, s)] = ("wood", BASE)
    blade = {}
    # (avance, lado): el lado positivo mira hacia el golpe.
    shape = {"chop": [(f, s) for f in (9, 10, 11, 12, 13) for s in (-1, 0, 1, 2, 3, 4, 5) if s < 3 or 1 < 14 - f < 7],
             "mine": [(12 - abs(s) * abs(s) / 16, s) for s in range(-6, 8)] + [(13 - abs(s) * abs(s) / 16, s) for s in range(-5, 7)],
             "dig": [(f, s) for f in (12, 13) for s in range(-1, 6)] + [(f, s) for f in (10, 11) for s in (4, 5)]}[kind]
    for f, s in shape:
        for g in (0, 0.5):
            blade[at(f + g, s)] = ("steel", BASE)
    return [outline(grip), outline(blade)]


CAN = """
..wwww......
.w....w...ww
wwwwwwww.www
wWWWwwwwwww.
wWwwwwwwww..
wwwwwwww....
wwwwwwww....
.wwwwww....."""


def can(hand, tilt):
    x0, y0 = round(hand[0]) - 1, round(hand[1]) - 1
    part = {}
    for j, line in enumerate(CAN.strip("\n").split("\n")):
        for i, c in enumerate(line):
            if c != ".":
                part[x0 + i, y0 + j + (tilt if i > 4 else 0)] = ("can", HI if c == "W" else BASE)
    return outline(part)


# --- poses ------------------------------------------------------------------------------------
FRAMES = {"idle": 4, "walk": 8, "chop": 6, "mine": 6, "dig": 6, "sow": 5, "pick": 5, "water": 8, "wave": 6}
# Por vista: hombro y mano en reposo del brazo izquierdo y del derecho de la pantalla.
REST = [(((26, 38), (22, 43)), ((37, 38), (41, 43))), (((28, 38), (25, 43)), ((39, 38), (41, 43))),
        (((30, 38), (31, 43)), ((31, 38), (32, 43))), (((25, 38), (23, 43)), ((37, 38), (40, 43))),
        (((26, 38), (22, 43)), ((37, 38), (41, 43)))]
BOOTS = [((24, 6), (34, 6)), ((26, 6), (34, 6)), ((27, 8), (27, 8)), ((24, 6), (32, 7)), ((24, 6), (34, 6))]
# Mano que trabaja, arriba y abajo. De espaldas queda detrás del cuerpo.
WORK = [((45, 33), (43, 43)), ((47, 33), (46, 43)), ((46, 33), (45, 43)), ((46, 32), (45, 40)), ((45, 32), (44, 41))]


def mix(a, b, t):
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def compose(action, frame, view):
    """Lista de piezas de atrás hacia delante y el balanceo del cuerpo."""
    side, back = view == 2, view > 2
    hands = [REST[view][0][1], REST[view][1][1]]
    shoulders = [REST[view][0][0], REST[view][1][0]]
    step = [(0, 0), (0, 0)]
    bob, prop, fall = 0, [], {}
    if action == "idle":
        bob = [0, 0, 1, 1][frame]
    elif action == "walk":
        s = math.sin(frame * math.pi / 4)
        bob = [1, 0, 0, 0, 1, 0, 0, 0][frame]
        run = [0, 1.5, 4, 1.5, 0][view]  # avance en pantalla
        for i, sign in enumerate((1, -1)):
            forward = s * sign
            up = max(0, math.cos(frame * math.pi / 4) * sign)
            down = 0 if side else (forward if not back else -forward)
            step[i] = (round(run * forward), round(2 * up + (max(0, -down) if not side else 0)))
            swing = -forward
            hands[i] = (hands[i][0] + swing * (3.4 if side else 1.2 if view in (1, 3) else 0),
                        hands[i][1] - abs(swing) * (1 if side else 0) + (0 if side else (swing if not back else -swing) * 1.3))
        # Siempre queda un pie en el suelo.
        ground = min(lift for _, lift in step)
        step = [(x, lift - ground) for x, lift in step]
    elif action in ("chop", "mine", "dig"):
        up = [0.55, 0.85, 1, 0.35, 0, 0.1][frame]
        bob = [0, 0, 0, 1, 2, 1][frame]
        hold = mix(WORK[view][1], WORK[view][0], up)
        angle = {"chop": 38, "mine": 42, "dig": 52}[action] - 128 * up
        prop = tool(action, hold, angle)
        ux, uy = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        hands[1] = hold
        if view in (1, 2):
            hands[0] = (hold[0] - 3 * ux - 1, hold[1] - 3 * uy + 1)
    elif action == "water":
        low = [0, 0, 1, 2, 2, 2, 1, 0][frame]
        bob = [0, 0, 0, 1, 1, 1, 0, 0][frame]
        hands[1] = (WORK[view][1][0] - 1, WORK[view][1][1] - 3)
        prop = [can(hands[1], low)]
        if frame in (3, 4, 5):
            x, y = round(hands[1][0]) + 10, round(hands[1][1]) + 4 + (frame - 3) * 2
            for i, (dx, dy) in enumerate(((0, 0), (1, 3), (-2, 4))):
                for q in ((0, 0), (0, 1), (1, 0), (1, 1)):
                    if y + dy + q[1] < 54:
                        fall[x + dx + q[0], y + dy + q[1]] = ("water", BASE if i else HI)
    elif action == "sow":
        t = [0, 0.6, 1, 0.7, 0.2][frame]
        bob = [0, 1, 1, 1, 0][frame]
        hands[1] = mix(hands[1], (WORK[view][1][0] + 1, WORK[view][1][1] - 2), t)
        for i, (dx, dy) in enumerate(((1, 5), (4, 6), (3, 9))):
            if frame in (2, 3):
                x, y = round(hands[1][0]) + dx, min(51, round(hands[1][1]) + dy + (frame - 2) * 3)
                fall.update({(x + a, y + b): ("seed", BASE if a or b else HI) for a in (0, 1) for b in (0, 1)})
    elif action == "pick":
        t = [0, 0.8, 1, 0.7, 0.4][frame]
        bob = [0, 2, 2, 1, 0][frame]
        reach = (WORK[view][1][0], WORK[view][1][1] + 2) if frame < 3 else (WORK[view][1][0] + 1, WORK[view][1][1] - 5)
        hands[1] = mix(hands[1], reach, t)
        if frame > 1:
            x, y = round(hands[1][0]), round(hands[1][1])
            leaf = {(x + i, y - 5 + j): ("leaf", BASE) for i, j in ((-2, 0), (-1, 1), (0, 0), (0, 1), (0, 2), (1, 1), (2, 0), (0, -1))}
            prop = [outline(leaf)]
    elif action == "wave":
        t = [0, 0.7, 1, 1, 1, 0.5][frame]
        out = {0: (47, 31), 1: (48, 31), 2: (45, 32), 3: (47, 31), 4: (47, 31)}[view]
        hands[1] = mix(hands[1], (out[0] + [0, 0, 1, -1, 1, 0][frame], out[1]), t)
    # El tronco y la cabeza bajan con el balanceo; las botas se quedan en el suelo.
    lower = lambda part: {(x, y + bob): k for (x, y), k in part.items()}
    arms = [[lower(p) for p in arm(shoulders[i], hands[i])] for i in (0, 1)]
    prop = [lower(p) for p in prop]
    torso = lower(outline(rows(TORSO[view], 24, 35)))
    boots = [boot(x + step[i][0], w, step[i][1]) for i, (x, w) in enumerate(BOOTS[view])]
    working = action not in ("idle", "walk")
    skull = lower(HEADS[view])
    if view == 0:
        order = [torso, *boots, *arms[0], *([] if working else arms[1]), skull, *(arms[1] if working else [])]
        order += prop[:]
        if working and prop:
            order += arms[1][1:]
    elif view == 1:
        order = [*([] if working else arms[1]), torso, *boots, *([] if prop and action in ("chop", "mine", "dig") else arms[0]), skull]
        if working:
            order += arms[1][:1] + prop + arms[1][1:]
            if action in ("chop", "mine", "dig"):
                order += arms[0]
    elif side:
        order = [*([] if working else arms[1]), boots[1], torso, boots[0], *([] if working else arms[0]), skull]
        if working:
            if action in ("chop", "mine", "dig"):
                order += arms[0][:1] + prop + arms[0][1:] + arms[1][1:]
            else:
                order += arms[1][:1] + prop + arms[1][1:]
    else:
        order = ([*arms[1], *prop] if working else []) + [*(arms[0] if view == 3 else []), torso, *boots,
                                                         *([] if view == 3 else arms[0]), *([] if working else arms[1]), skull]
    return order + [fall]


def paint(parts, flip):
    """Aplana, refleja y calcula la luz: sombra a la derecha y abajo, brillo arriba a la izquierda."""
    flat, owner = {}, {}
    for n, part in enumerate(parts):
        for p, k in part.items():
            flat[p], owner[p] = k, n
    if flip:
        flat = {(63 - x, y): k for (x, y), k in flat.items()}
        owner = {(63 - x, y): n for (x, y), n in owner.items()}
    out = {}
    for (x, y), (mat, tone) in flat.items():
        if tone == BASE and mat not in ("button", "water", "seed", "band"):
            edge = lambda q: q not in flat or flat[q][1] == INK or owner[q] != owner[x, y]
            if edge((x + 1, y)) or edge((x, y + 1)):
                tone = SH
            elif edge((x - 1, y)) and edge((x, y - 1)) or mat in ("shirt", "boots", "steel") and edge((x, y - 1)):
                tone = HI
        out[x, y] = (mat, tone)
    return prune(out)


def put(image, cells, col, row):
    for (x, y), (mat, tone) in cells.items():
        assert 0 <= x < 64 and 0 <= y < 64, ("fuera de la celda", col, row, x, y)
        image.putpixel((col * 64 + x, row * 64 + y), tuple(bytes.fromhex(RAMP[mat][tone])) + (255,))


# 0 = E, 1 = SE, 2 = S, 3 = SO, 4 = O, 5 = NO, 6 = N, 7 = NE  ->  vista y reflejo
DIRS = [(2, False), (1, False), (0, False), (1, True), (2, True), (3, True), (4, False), (3, False)]
STYLES = ["corto", "rizado", "melena", "despeinado", "coleta", "tazon"]
HATS = ["paja", "gorra"]


def cover(hat, view):
    """El sombrero tapa todo el cráneo por encima de su ala, sin asomar piel."""
    low = {}
    for x, y in hat:
        low[x] = max(low.get(x, 0), y)
    main_mat = Counter(m for m, t in hat.values() if t == BASE).most_common(1)[0][0]
    gap = {p: (main_mat, t) for p, (m, t) in HEADS[view].items() if p not in hat and p[1] < low.get(p[0], 0)}
    full = {**gap, **hat}
    return {p: (k[0], INK) if any(q not in full for q in near(p)) else (k[0], BASE) if p in gap else k for p, k in full.items()}


def turn(layer, flip):
    """Refleja la pieza y deja el brillo en el lado izquierdo."""
    if not flip:
        return layer
    out = {(63 - x, y): (m, BASE if t == HI else t) for (x, y), (m, t) in layer.items()}
    for p, (m, t) in layer.items():
        if t == HI and out.get(p, ("", INK))[1] == BASE and out[p][0] == m:
            out[p] = (m, HI)
    return out


def under(hair, hat):
    """Cabello visible bajo un sombrero: nada por encima del ala."""
    low = {}
    for x, y in hat:
        low[x] = max(low.get(x, 0), y)
    rim = min(low.values())
    return prune({(x, y): k for (x, y), k in hair.items() if y >= low.get(x, rim)})


# --- retrato: busto y expresiones ---------------------------------------------------------------
TONES = {("skin", BASE): (253, 218, 182), ("skin", SH): (246, 173, 122), ("skin", HI): (255, 234, 208),
         ("shirt", BASE): (241, 69, 46), ("shirt", SH): (192, 45, 28), ("shirt", HI): (255, 112, 85),
         ("pants", BASE): (22, 126, 196), ("pants", HI): (84, 170, 230), ("pants", INK): (20, 46, 76),
         ("button", BASE): (255, 233, 200)}


def bust():
    got = read("base", {"bg": BODY["bg"], "ink": BODY["ink"], **TONES}, BUST)
    out = {p: k for p, k in got.items() if isinstance(k, tuple)}
    for p, k in got.items():
        if k == "ink":
            touch = Counter(got[q][0] for q in near(p) if isinstance(got.get(q), tuple))
            out[p] = ("shirt" if touch["shirt"] or p[1] > 51 else "skin", INK)
    return out


# Mitad izquierda de cada expresión, columnas 16 a 31; la derecha es su reflejo salvo el brillo del ojo.
# K línea, D ojo oscuro, I iris, W brillo, B ceja, M boca, R lengua, T gota.
FACE = {"K": "7a4226", "D": "24120f", "I": "292139", "W": "fff2d5", "B": "4f2614", "M": "5a1c1c", "R": "e8806c", "T": "84e2ec"}
EYE = [".....DDD........", "....DWWDD.......", "....DWWDD.......", "....DDDDD.......", "....DIIID.......", "....DIIID.......", ".....III........"]
SHUT = ["................", "................", "......KK........", ".....KKKK.......", "....KK..KK......", "....K....K......", "................"]
CALM = ["................", "................", "................", "....K....K......", "....KK..KK......", ".....KKKK.......", "................"]
SMILE = ["................", "............K...", ".............KKK", "................", "................"]
LAUGH = ["................", "..........KKKKKK", "...........KMMMM", "...........KMRRR", "............KKKK"]
# nombre: filas 32 a 42 (cejas y ojos) y filas 42 a 46 (boca)
MOODS = {
    "tranquila": (["................", ".....BBBB.......", "................"] + EYE + ["................"], SMILE),
    "felicidad": ([".....BBBB.......", "....BB..........", "................"] + EYE + ["................"], LAUGH),
    "risa": ([".....BBBB.......", "....B....B......", "................"] + SHUT + ["................"], LAUGH),
    "sorpresa": ([".....BBBB.......", "....B....B......", "................", "......DD........", ".....DWWD.......", "....DDWWDD......", "....DDDDDD......",
                  "....DIIIID......", ".....DIID.......", "......DD........", "................"],
                 ["................", "..............KK", ".............KMM", ".............KMR", "..............KK"]),
    "concentracion": (["................", ".....BB.........", ".......BB.......", "................", "....KKKKK.......", "....DWWDD.......", "....DIIID.......",
                       "....DIIID.......", ".....III........", "................", "................"],
                      ["................", "................", ".............KKK", "................", "................"]),
    "cansancio": (["................", ".......BB.......", "....BBB.........", "................", "................", "....KKKKK.......", "....DDDDD.......",
                   "....DIIID.......", ".....KKK........", "................", "................"],
                  ["................", "................", ".............KKK", "............K...", "................"]),
    "orgullo": (["......BBB.......", "....BB..........", "................"] + CALM + ["................"],
                ["................", "...........K....", "............KKKK", "................", "................"]),
    "sueno": (["................", "................", ".....BBBB......."] + CALM + ["................"],
              ["................", "................", "..............KK", "..............MM", "..............KK"]),
}


def faces():
    """faces.png: una columna por expresión; arriba cejas y ojos, abajo la boca."""
    sheet = Image.new("RGBA", (64 * len(MOODS), 128))
    for col, (name, halves) in enumerate(MOODS.items()):
        for part, (lines, top) in enumerate(zip(halves, (32, 42))):
            assert len(lines) == (11, 5)[part] and all(len(line) == 16 for line in lines), name
            for j, line in enumerate(lines):
                line = line if part else "." + line[:-1]  # ojos una columna más juntos
                for i, c in enumerate(line):
                    if c == ".":
                        continue
                    for x in (16 + i, 47 - i):
                        # Al reflejar, el brillo se queda a la izquierda del ojo.
                        k = "W" if x > 31 and line[47 - x + 1:47 - x + 2] == "W" else "D" if x > 31 and c == "W" else c
                        k = c if name == "sorpresa" else k
                        sheet.putpixel((col * 64 + x, part * 64 + top + j), tuple(bytes.fromhex(FACE[k])) + (255,))
        if name == "cansancio":
            for x, y, c in ((47, 28, "T"), (46, 29, "T"), (47, 29, "W"), (46, 30, "T"), (47, 30, "T"), (48, 29, "T"), (48, 30, "T"), (47, 31, "T")):
                sheet.putpixel((col * 64 + x, y), tuple(bytes.fromhex(FACE[c])) + (255,))
    sheet.save(OUT / "faces.png")


def portrait():
    """bust.png: mismas columnas que head.png, con el busto en la columna vacía."""
    sheet = Image.new("RGBA", (64 * 21, 64))
    put(sheet, HEADS[BUST], 6, 0)
    # Usar el juego completo de capas frontales mientras falten maestros de busto.
    # Mantener juntos sombreros y recortes de pelo para que coincidan sus bordes.
    if not all((SRC.parent / "retrato" / (name + ".png")).exists()
               for name in STYLES + ["paja", "gorra"]):
        with Image.open(OUT / "head.png") as heads:
            for i in range(21):
                if i == 6:
                    continue
                x = i * 64 + 16
                layer = heads.crop((x, 136, x + 32, 168)).resize((64, 64), Image.NEAREST)
                layer.paste((0, 0, 0, 0), (20, 36, 44, 47))
                sheet.paste(layer, (64 * i, 0))
        sheet.save(OUT / "bust.png")
        return
    hair = [piece(s, HAIR, BUST) for s in STYLES]
    for i, layer in enumerate(hair):
        put(sheet, layer, i, 0)
    for j, (name, colors) in enumerate((("paja", STRAW), ("gorra", CAP))):
        hat = cover(piece(name, colors, BUST), BUST)
        put(sheet, hat, 7 + j, 0)
        for i, layer in enumerate(hair):
            put(sheet, under(layer, hat), 9 + 6 * j + i, 0)
    sheet.save(OUT / "bust.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for action, count in FRAMES.items():
        sheet = Image.new("RGBA", (64 * count, 512))
        for row, (view, flip) in enumerate(DIRS):
            for frame in range(count):
                put(sheet, paint(compose(action, frame, view), flip), frame, row)
        sheet.save(OUT / (action + ".png"))
    # Columnas: 0-5 peinados, 6 vacía, 7 paja, 8 gorra, 9-14 peinados bajo la paja, 15-20 bajo la gorra.
    hair = [[piece(s, HAIR, v) for v in range(5)] for s in STYLES]
    hats = [[cover(piece("paja", STRAW, v), v) for v in range(5)],
            [cover(piece("gorra", CAP, 4 if v == 3 else v), v) for v in range(5)]]
    sheet = Image.new("RGBA", (64 * 21, 512))
    for row, (view, flip) in enumerate(DIRS):
        for i in range(6):
            put(sheet, turn(hair[i][view], flip), i, row)
            for j in range(2):
                put(sheet, turn(under(hair[i][view], hats[j][view]), flip), 9 + 6 * j + i, row)
        for j in range(2):
            put(sheet, turn(hats[j][view], flip), 7 + j, row)
    sheet.save(OUT / "head.png")


if __name__ == "__main__":
    HEADS = [head(v) for v in range(5)] + [bust()]
    main()
    faces()
    portrait()
