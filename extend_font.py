#!/usr/bin/env python3
"""Anade acentos del espanol (pixelados) a la fuente MS Sans Serif de 98.css.
Uso: extend_font.py entrada.ttf salida.ttf
Rejilla: 1 pixel = U unidades (4096/11). x-height = 6 px, altura de mayuscula = 9 px.
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.recordingPen import RecordingPen

U = 4096 / 11.0  # 372.36

src, dst = sys.argv[1], sys.argv[2]
reg_src = sys.argv[3] if len(sys.argv) > 3 else None
f = TTFont(src)
gs = f.getGlyphSet()
cmap = f.getBestCmap()
glyf, hmtx = f["glyf"], f["hmtx"]
order = list(f.getGlyphOrder())


def px(v):
    return int(round(v))


def rect(pen, col, row, w=1, h=1):
    x0, x1 = px(col * U), px((col + w) * U)
    y0, y1 = px(row * U), px((row + h) * U)
    pen.moveTo((x0, y0)); pen.lineTo((x0, y1)); pen.lineTo((x1, y1)); pen.lineTo((x1, y0)); pen.closePath()


def width_px(base):
    return int(round(hmtx[cmap[ord(base)]][0] / U)) - 1  # sin el espacio lateral


def build(base, marks, dotless=False, drop_below=None):
    """Copia el contorno de `base` y le anade pixeles. marks = [(col,row,w,h)]"""
    name_base = cmap[ord(base)]
    pen = TTGlyphPen(gs)
    if dotless:
        # i sin punto: solo el cuerpo (filas 0..5)
        bw = glyf[name_base].xMax
        pen.moveTo((0, 0)); pen.lineTo((0, px(6 * U))); pen.lineTo((bw, px(6 * U))); pen.lineTo((bw, 0)); pen.closePath()
    else:
        rp = RecordingPen(); gs[name_base].draw(rp)
        for op, args in rp.value:
            getattr(pen, op)(*args)
    for m in marks:
        rect(pen, *m)
    return pen.glyph(), hmtx[name_base][0]


def acute(w, caps):
    lo = (w - 1) // 2
    r = 10 if caps else 7
    return [(lo, r), (lo + 1, r + 1)]


def diaeresis(w, caps):
    r = 10 if caps else 7
    left, right = (1, max(3, w - 2)) if w >= 4 else (0, 0)
    return [(left, r), (right, r)] if w >= 4 else [(0, r)]


def tilde(w, caps):
    r = 10 if caps else 7
    # ~ de cuatro pixeles: sube a la izquierda y baja a la derecha
    c = max(0, (w - 4) // 2)
    return [(c, r), (c + 1, r + 1), (c + 2, r + 1), (c + 3, r)]



def add_glyph(ch, glyph, adv):
    name = "uni%04X" % ord(ch)
    if name not in order:
        order.append(name)
    glyf[name] = glyph
    glyph.recalcBounds(glyf)
    hmtx[name] = (adv, getattr(glyph, "xMin", 0))
    for t in f["cmap"].tables:
        if t.isUnicode():
            t.cmap[ord(ch)] = name


def drawn(cells, adv_px):
    pen = TTGlyphPen(gs)
    for c, r in cells:
        rect(pen, c, r)
    return pen.glyph(), px(adv_px * U)


EXTRA = {
    "<": drawn([(3, 7), (2, 6), (1, 5), (0, 4), (1, 3), (2, 2), (3, 1)], 5),
    ">": drawn([(0, 7), (1, 6), (2, 5), (3, 4), (2, 3), (1, 2), (0, 1)], 5),
    "`": drawn([(0, 8), (1, 7)], 3),
}
pen = TTGlyphPen(gs)
rect(pen, 0, -2, 1, 11)
EXTRA["|"] = (pen.glyph(), px(2 * U))

# caracteres que faltan: copiar de la fuente normal (negrita) o dibujarlos
reg = TTFont(reg_src) if reg_src else None
for code in range(32, 127):
    ch = chr(code)
    if code in cmap:
        continue
    if reg is not None and code in reg.getBestCmap():
        rgs = reg.getGlyphSet(); rn = reg.getBestCmap()[code]
        rp = RecordingPen(); rgs[rn].draw(rp)
        pen = TTGlyphPen(rgs)
        for op, args in rp.value:
            getattr(pen, op)(*args)
        add_glyph(ch, pen.glyph(), reg["hmtx"][rn][0])
    elif ch in EXTRA:
        g, adv = EXTRA[ch]
        add_glyph(ch, g, adv)
cmap = f.getBestCmap()

new = {}
vowels = {"a": "á", "e": "é", "i": "í", "o": "ó", "u": "ú",
          "A": "Á", "E": "É", "I": "Í", "O": "Ó", "U": "Ú"}
for b, a in vowels.items():
    w = width_px(b)
    new[a] = build(b, acute(w, b.isupper()), dotless=(b == "i"))
for b, a in (("u", "ü"), ("U", "Ü")):
    w = width_px(b)
    new[a] = build(b, diaeresis(w, b.isupper()))
for b, a in (("n", "ñ"), ("N", "Ñ")):
    w = width_px(b)
    new[a] = build(b, tilde(w, b.isupper()))

# ¡ y ¿ : "!" y "?" girados 180 grados dentro de su caja
for b, a in (("!", "¡"), ("?", "¿")):
    nb = cmap[ord(b)]
    rp = RecordingPen(); gs[nb].draw(rp)
    top = px(9 * U)
    bw = glyf[nb].xMax + glyf[nb].xMin
    pen = TTGlyphPen(gs)
    adv = hmtx[nb][0]
    for op, args in rp.value:
        args = tuple((bw - x, top - y) for x, y in args) if args else args
        getattr(pen, op)(*args)
    # invertir en vertical cambia el sentido de los contornos: se corrige con reverse
    g = pen.glyph()
    new[a] = (g, adv)

for ch, (glyph, adv) in new.items():
    name = "uni%04X" % ord(ch)
    order.append(name)
    glyf[name] = glyph
    glyph.recalcBounds(glyf)
    hmtx[name] = (adv, getattr(glyph, "xMin", 0))
    for t in f["cmap"].tables:
        if t.isUnicode():
            t.cmap[ord(ch)] = name

f.setGlyphOrder(order)
# las mayusculas acentuadas llegan hasta la fila 11 (12 px)
top_needed = px(12 * U)
f["hhea"].ascent = max(f["hhea"].ascent, top_needed)
f["OS/2"].sTypoAscender = max(f["OS/2"].sTypoAscender, top_needed)
f["OS/2"].usWinAscent = max(f["OS/2"].usWinAscent, top_needed)
if "post" in f and getattr(f["post"], "formatType", 3.0) == 2.0:
    f["post"].extraNames = []
    f["post"].mapping = {}
f["maxp"].numGlyphs = len(order)
f.save(dst)
print("OK", dst, len(order), "glifos")
