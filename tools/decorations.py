"""Cercas y bancos sobre la cuadrícula: assets/decorations/isometric.png, 6 × 3 cuadros de 64 × 48.

Cuadros 0 a 15: cerca unida según la máscara de vecinas (1 = x+1, 2 = y+1, 4 = x-1, 8 = y-1).
Cuadros 16 y 17: banco a lo largo de x y de y. El suelo del centro queda en (32, 34).
Uso: python3 tools/decorations.py
"""
from pathlib import Path
from PIL import Image, ImageDraw

W, H, CX, CY = 64, 48, 32, 34
INK, DARK, MID, SIDE, LIGHT, SHINE = ("#542d1b", "#743d22", "#99552d", "#bf7338", "#e8a861", "#ffdb99")
WAYS = [(1, 0), (0, 1), (-1, 0), (0, -1)]


def rail(d, way):
    sx, sy = (way[0] - way[1]), (way[0] + way[1])
    for z in (8, 17):
        for i in range(17):
            x, y = CX + i * sx, CY + (i // 2) * sy - z
            d.line((x, y - 1, x, y + 5), fill=INK)
            d.line((x, y, x, y + 4), fill=LIGHT)
            d.point((x, y), fill=SHINE)
            d.line((x, y + 3, x, y + 4), fill=SIDE)


def fence(mask):
    t = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(t)
    for i in (2, 3):
        if mask >> i & 1:
            rail(d, WAYS[i])
    d.rectangle((CX - 4, CY - 23, CX + 3, CY + 3), fill=INK)
    d.rectangle((CX - 3, CY - 22, CX + 2, CY + 2), fill=MID)
    d.line((CX - 3, CY - 22, CX - 3, CY + 2), fill=SIDE)
    d.rectangle((CX - 3, CY - 22, CX + 2, CY - 19), fill=SHINE)
    for i in (0, 1):
        if mask >> i & 1:
            rail(d, WAYS[i])
    return t


def bench(side):
    """side 1: a lo largo de x, baja hacia la derecha. side -1: a lo largo de y."""
    t = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(t)
    at = lambda i, across, z: (CX + side * i - side * across * 2, CY + i // 2 + across - z)

    def plank(across, z, tall, face, top):
        for i in range(-18, 19):
            x, y = at(i, across, z)
            d.line((x, y - 1, x, y + tall), fill=INK)
        for i in range(-17, 18):
            x, y = at(i, across, z)
            d.line((x, y, x, y + tall - 1), fill=face)
            d.point((x, y), fill=top)

    for i in (-14, 14):
        x, y = at(i, -3, 0)
        d.rectangle((x - 2, y - 22, x + 1, y + 1), fill=INK)
        d.rectangle((x - 1, y - 21, x, y), fill=MID)
    plank(-3, 21, 5, SIDE, LIGHT)
    plank(-3, 14, 4, SIDE, LIGHT)
    for i in (-14, 14):
        x, y = at(i, 3, 0)
        d.rectangle((x - 2, y - 9, x + 1, y + 1), fill=INK)
        d.rectangle((x - 1, y - 8, x, y), fill=MID)
    for across, z in ((-2, 9), (0, 9), (2, 9)):
        plank(across, z, 3, LIGHT, SHINE)
    plank(3, 8, 3, SIDE, LIGHT)
    return t


sheet = Image.new("RGBA", (W * 6, H * 3))
for n in range(18):
    sheet.paste(fence(n) if n < 16 else bench(1 if n == 16 else -1), (n % 6 * W, n // 6 * H))
sheet.save(Path(__file__).parent.parent / "assets/decorations/isometric.png")
