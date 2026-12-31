"""Personajes V2: traduce las láminas ilustradas a píxeles reales en celdas de 96 × 96.

Uso, desde la raíz y con Pillow:  python3 tools/personajes_v2.py [carpeta de salida]
Las láminas de docs/arte/maestros/v2 definen la silueta y el volumen. Aquí se reducen con una misma escala, cada
zona solo admite sus materiales, y la cara, los botones y el bolsillo se dibujan a mano píxel a píxel para que
sean idénticos en todas las variantes. Es el prototipo de la lámina maestra: todavía no genera animaciones.
"""
import math
import sys
from collections import Counter
from pathlib import Path
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "docs/arte/maestros/v2"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/arte/personajes-v2"

CELL, FEET = 96, (48, 86)  # celda y punto de apoyo
STEP = 618 / 62  # píxeles de lámina por píxel de juego: el chico con sombrero mide 62 de alto
BOOTS, HEAD = 8, 27  # filas contadas desde el suelo donde acaban las botas y empieza la cabeza
VIEWS = ["frente", "tres_cuartos", "perfil", "espalda"]

INK = "4a1d14"
RAMP = {  # de sombra profunda a brillo
    "piel": ["d6805c", "f2aa7c", "ffcda0", "ffdeba"], "morena": ["78381e", "a0502c", "c66e40", "dc8858"],
    "castano": ["602418", "803220", "a0482a", "c46e46"], "rojizo": ["9a3010", "c44a1c", "ea6426", "ff9450"],
    "rubio": ["c4781e", "eca428", "fcc846", "ffe48c"], "azabache": ["1c1a3a", "2c2c5c", "42447c", "787cb4"],
    "caoba": ["401e1c", "582c28", "743e36", "965a4c"], "paja": ["c47624", "eea038", "fcc458", "ffdc80", "fff0b8"],
    "roja": ["8c1818", "ba201e", "e22c26", "f65640"], "crema": ["cea88c", "eed8b4", "fff0d4"],
    "azul": ["143c7a", "1c56a6", "2670cc", "5c9ce8"], "verde": ["124a26", "1c6830", "2a8a3e", "6eb45a"],
    "bota": ["682c18", "924222", "b4582e", "da8858"], "oro": ["c8821e", "f6be28", "ffe88c"],
    "cinta": ["aa1c1c", "e22c26"], "rosa": ["c83c6e", "f0789c", "ffb4c4"],
}
BLUSH = {"piel": "f8a084", "morena": "d8643c"}


def rgb(code):
    return tuple(bytes.fromhex(code))


def lab(c):
    r, g, b = (((v / 255 + .055) / 1.055) ** 2.4 if v > 10 else v / 3294.6 for v in c)
    f = lambda t: t ** (1 / 3) if t > .008856 else 7.787 * t + 16 / 116
    x, y, z = f((.4124 * r + .3576 * g + .1805 * b) / .9505), f(.2126 * r + .7152 * g + .0722 * b), f((.0193 * r + .1192 * g + .9505 * b) / 1.089)
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)


def figures(im):
    """Cajas de las figuras sobre el fondo magenta, de izquierda a derecha."""
    r, g, b = im.split()
    mask = ImageChops.lighter(ImageChops.lighter(ImageChops.invert(r), g), ImageChops.invert(b)).point(lambda v: 255 * (v > 70))
    full = [x for x in range(im.width) if mask.crop((x, 0, x + 1, im.height)).getbbox()]
    out, start, last = [], full[0], full[0]
    for x in full[1:] + [10 ** 6]:
        if x - last > 20:
            if last - start > 40:
                top, bottom = mask.crop((start, 0, last + 1, im.height)).getbbox()[1::2]
                out.append((start, top, last + 1, bottom))
            start = x
        last = x
    return out


def around(x, y):
    return (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)


def closed(cells):
    """Contorno de tinta cerrado y sin píxeles sueltos."""
    while loose := [p for p in cells if sum(q in cells for q in around(*p)) < 2]:
        for p in loose:
            del cells[p]
    for p in [p for p in cells if any(q not in cells for q in around(*p))]:
        cells[p] = INK
    return cells


def reduce(im, box, step, zone, ground):
    """zone(fila desde el suelo) -> materiales permitidos. Devuelve {(x, y): color} con el suelo en y = ground."""
    height, middle = round((box[3] - box[1]) / step), (box[0] + box[2]) / 2
    step_y = (box[3] - box[1]) / height
    half = math.ceil((box[2] - box[0]) / step / 2) + 1
    pixels, memo, cells = im.load(), {}, {}

    def match(c, mats):
        c = tuple(v >> 2 << 2 for v in c)
        if (c, mats) not in memo:
            r, g, b = c
            if min(r, b) - g > 90 and abs(r - b) < 70:
                memo[c, mats] = None
            elif r < 92 and g < 44 and b < 40 and r >= b:
                memo[c, mats] = INK
            else:
                memo[c, mats] = min((t for m in mats for t in RAMP[m]), key=lambda t: math.dist(lab(c), lab(rgb(t))))
        return memo[c, mats]

    for row in range(height):
        mats = zone(height - 1 - row)
        for x in range(-half, half):
            tally = Counter()
            for j in range(int(box[1] + row * step_y), int(box[1] + (row + 1) * step_y)):
                for i in range(int(middle + x * step), int(middle + (x + 1) * step)):
                    if 0 <= i < im.width:
                        tally[match(pixels[i, min(j, im.height - 1)], mats)] += 1
            total = sum(tally.values())
            if not total or tally.pop(None, 0) > total * .5:
                continue
            if tally[INK] > total * .42:
                cells[x, ground - height + row] = INK
            else:
                tally.pop(INK, None)
                if tally:
                    cells[x, ground - height + row] = tally.most_common(1)[0][0]
    # Quita motas: un tono rodeado por cuatro vecinos de otro único color.
    for p in list(cells):
        ring = Counter(cells.get(q) for q in around(*p))
        tone, n = ring.most_common(1)[0]
        if n == 4 and tone not in (None, INK, cells[p]):
            cells[p] = tone
    return closed(cells)


# --- detalles dibujados a mano. Posiciones respecto al centro de las botas y al suelo --------------
EYE = [".##.", "#W##", "#W##", "####", "#ii#", ".##."]
SIDE_EYE = [".#.", "#W#", "#W#", "###", "#i#", ".#."]
MOUTH = ["M....M", "MMMMMM", ".MTTM."]
SIDE_MOUTH = ["..M", "MMM", ".MM"]
FACE_INK = {"#": "36140e", "W": "fffaf0", "i": "7a3a20", "M": "8c1c18", "R": "c42a22", "T": "f8705c"}
# vista: ojos (x, ancho), boca, mejillas (x, ancho), límites de la cara
FACE = {"frente": ([(-7, 4), (3, 4)], (-3, MOUTH), [(-10, 3), (7, 3)], (-8, 7)),
        "tres_cuartos": ([(-2, 4), (7, 3)], (2, MOUTH), [(-6, 3), (8, 2)], (-4, 10)),
        "perfil": ([(8, 3)], (9, SIDE_MOUTH), [(4, 3)], (4, 11))}
POCKET = ["dddddddd", "d.l..l.d", "d......d", "d......d", ".dl..ld.", "..dddd.."]


def stamp(cells, art, x, y, key):
    for j, line in enumerate(art):
        for i, c in enumerate(line):
            if c in key:
                cells[x + i, y + j] = key[c]


def face(cells, view, skin, dx=0, dy=0, lashes=False):
    eyes, (mx, mouth), cheeks, (left, right) = FACE[view]
    # Borra las facciones de la lámina, sin tocar el contorno ni el flequillo.
    for y in range(-40, -29):
        for x in range(left, right + 1):
            p = x + dx, y + dy
            if p in cells and all(q in cells for q in around(*p)):
                on_eye = any(ex <= x < ex + w for ex, w in eyes)
                if y > -40 or on_eye:
                    cells[p] = RAMP[skin][2]
    for x, w in cheeks:
        for i in range(w):
            for j in range(2):
                cells[x + dx + i, -34 + dy + j] = BLUSH[skin]
    for x, w in eyes:
        stamp(cells, EYE if w == 4 else SIDE_EYE, x + dx, -40 + dy, FACE_INK)
        if lashes and view != "perfil":
            outer = x - 1 if x < 0 else x + w
            cells[outer + dx, -39 + dy] = INK
    stamp(cells, mouth, mx + dx, -33 + dy, FACE_INK)


def buttons(cells, pants):
    gold = {p for p, c in cells.items() if c in RAMP["oro"] and -26 < p[1] < -14}
    while gold:
        group, stack = set(), [gold.pop()]
        while stack:
            x, y = stack.pop()
            group.add((x, y))
            for q in [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                if q in gold:
                    gold.remove(q)
                    stack.append(q)
        for p in group:
            cells[p] = RAMP[pants][2]
        if len(group) > 2:
            x, y = (round(sum(p[i] for p in group) / len(group) - .5) for i in (0, 1))
            stamp(cells, ["lb", "bs"], x, y, {"l": "ffe88c", "b": "f6be28", "s": "c8821e"})


def tidy(cells, tones, least, top, bottom):
    """Los restos de un material (menos de `least` píxeles juntos) toman el color de su alrededor."""
    left = {p for p, c in cells.items() if c in tones and top <= p[1] < bottom}
    while left:
        group, stack = set(), [left.pop()]
        while stack:
            p = stack.pop()
            group.add(p)
            for q in around(*p):
                if q in left:
                    left.remove(q)
                    stack.append(q)
        if len(group) < least:
            edge = Counter(cells[q] for p in group for q in around(*p) if q in cells and q not in group and cells[q] != INK)
            for p in group:
                cells[p] = edge.most_common(1)[0][0] if edge else INK


def character(sheet, slot, view, skin="piel", hair="castano", shirt="roja", pants="azul", hat=(), long=False, dx=0, dy=0, lashes=False, raw=False):
    im = Image.open(SRC / (sheet + ".png")).convert("RGB")

    def zone(row):
        if row < BOOTS:
            return ("bota",)
        if row < HEAD:
            return (shirt, pants, skin, "oro") + ((hair,) if long else ())
        return (hair, skin) + tuple(hat)

    cells = reduce(im, figures(im)[slot], STEP, zone, 0)
    sole = [x for x, y in cells if y == -4]
    middle = (min(sole) + max(sole) + 1) // 2
    cells = {(x - middle, y): c for (x, y), c in cells.items()}
    if raw:
        return cells
    if "cinta" in hat:
        tidy(cells, RAMP["cinta"], 24, -70, -HEAD)
    if "paja" in hat:
        tidy(cells, RAMP["paja"], 24, -HEAD - 15, -HEAD + 3)
    tidy(cells, RAMP[hair], 5, -HEAD - 12, -HEAD)
    if long:
        tidy(cells, RAMP[hair], 12, -HEAD, -BOOTS)
    tidy(cells, RAMP["oro"], 99, -33, -25)
    buttons(cells, pants)
    if view != "espalda":
        face(cells, view, skin, dx, dy, lashes)
    if view in ("frente", "tres_cuartos"):
        light, dark = RAMP[pants][3], RAMP[pants][1]
        left = -4 if view == "frente" else 0
        for x in range(left - 1, left + 9):
            for y in range(-20, -13):
                if cells.get((x, y)) in RAMP[pants]:
                    cells[x, y] = RAMP[pants][2]
        stamp(cells, POCKET, left, -20, {"d": dark, "l": light})
    return cells


def portrait(sheet, neck, hair, shirt, pants, hat=(), skin="piel"):
    """Busto de 96 × 96. `neck` es la fila, contada desde abajo, donde empieza la cabeza."""
    im = Image.open(SRC / (sheet + ".png")).convert("RGB")
    RAMP["rostro"] = [FACE_INK[c] for c in "WiMRT"] + [BLUSH[skin]]
    box = figures(im)[0]
    cells = reduce(im, box, im.height / CELL, lambda row: (shirt, pants, skin, "oro") if row < neck else (hair, skin, "rostro") + tuple(hat), CELL + 1)
    tidy(cells, RAMP["oro"], 8, CELL - 26, CELL + 2)
    # Los rojos de la boca solo valen en la boca, y los del pelo solo fuera de ella.
    warm = {FACE_INK["M"]: RAMP[hair][1], FACE_INK["R"]: RAMP[hair][1], FACE_INK["T"]: RAMP[skin][1]}
    if shirt == "crema":
        warm[RAMP[skin][3]] = RAMP["crema"][2]
    for (x, y), c in cells.items():
        mouth = -13 < x < 10 and 57 <= y < 68
        if mouth and c not in RAMP[skin] + [INK, BLUSH[skin]]:
            cells[x, y] = FACE_INK["T" if y > 61 and c not in (FACE_INK["M"], FACE_INK["R"]) or c == RAMP["cinta"][1] else "R"]
        elif not mouth:
            cells[x, y] = warm.get(c, c)
    out = Image.new("RGBA", (CELL, CELL))
    for (x, y), c in cells.items():
        if 0 <= x + CELL // 2 < CELL and 0 <= y < CELL:
            out.putpixel((x + CELL // 2, y), rgb(c) + (255,))
    return out


def draw(cells, size=CELL, feet=FEET):
    out = Image.new("RGBA", (size, size))
    for (x, y), c in cells.items():
        out.putpixel((feet[0] + x, feet[1] + y), rgb(c) + (255,))
    return out


BOY, GIRL = {}, dict(hair="rojizo", shirt="crema", pants="verde", long=True, lashes=True, dy=-1)
STRAW, FLOWER = ("paja", "cinta"), ("paja", "rosa")
ROWS = {
    "chico con sombrero": [("chico_paja", v, v, dict(BOY, hat=STRAW)) for v in range(4)],
    "chico": [("chico_pelo", v, v, BOY) for v in range(4)],
    "chica": [("chica", v, v, dict(GIRL, hat=("oro",), dx=(-1, 0, 1, 0)[v])) for v in range(4)],
    "chica con sombrero": [("chica_paja", v, v, dict(GIRL, hat=FLOWER, dx=(-1, 0, 1, 0)[v])) for v in range(4)],
    "peinados": [("peinados", 0, 0, dict(hair="rubio")), ("peinados", 1, 0, dict(hair="azabache")),
                 ("peinados", 2, 0, dict(hair="rojizo", long=True)), ("peinados", 3, 0, dict(hair="caoba", skin="morena"))],
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (CELL * 4, CELL * len(ROWS)))
    for j, (name, row) in enumerate(ROWS.items()):
        for i, (source, slot, view, kw) in enumerate(row):
            cell = draw(character(source, slot, VIEWS[view], **kw))
            left, top, right, bottom = cell.getbbox()
            assert bottom == FEET[1] and left > 0 and right < CELL and top > 0, (name, i)
            print(f"{name:20} {VIEWS[view]:13} {right - left} x {bottom - top}")
            sheet.paste(cell, (i * CELL, j * CELL))
    sheet.save(OUT / "personajes.png")
    faces = Image.new("RGBA", (CELL * 2, CELL))
    faces.paste(portrait("retrato_chico", 27, "castano", "roja", "azul", STRAW), (0, 0))
    faces.paste(portrait("retrato_chica", 27, "rojizo", "crema", "verde", ("oro",)), (CELL, 0))
    faces.save(OUT / "retratos.png")
