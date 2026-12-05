#!/usr/bin/env python3
"""Recorta iconos de la hoja del usuario (8 columnas x 10 filas, fondo turquesa)."""
import sys, os
from collections import deque
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
im = Image.open(SRC).convert("RGB")
W, H = im.size
COLS, ROWS = 8, 10
cw, ch = W / COLS, H / ROWS
BG = (0, 128, 128)

# (nombre, fila, columna) con indices desde 1
WANTED = [
    ("chrome", 5, 7),
    ("folder", 3, 5),
    ("notepad", 6, 5),
    ("control", 7, 6),
    ("globe", 5, 5),
    ("house", 4, 5),
    ("discord", 3, 1),
    ("twitch", 9, 1),
]

def near_bg(p, tol=70):
    return abs(p[0]-BG[0]) + abs(p[1]-BG[1]) + abs(p[2]-BG[2]) < tol

for name, r, c in WANTED:
    x0, y0 = int((c-1)*cw), int((r-1)*ch)
    x1, y1 = int(c*cw), int(r*ch)
    cell = im.crop((x0, y0, x1, y1))
    w, h = cell.size
    px = cell.load()
    # fondo = zona casi turquesa conectada con el borde de la celda
    bg = [[False]*w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h-1):
            if near_bg(px[x, y]) and not bg[y][x]:
                bg[y][x] = True; q.append((x, y))
    for y in range(h):
        for x in (0, w-1):
            if near_bg(px[x, y]) and not bg[y][x]:
                bg[y][x] = True; q.append((x, y))
    while q:
        x, y = q.popleft()
        for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
            nx, ny = x+dx, y+dy
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and near_bg(px[nx, ny]):
                bg[ny][nx] = True; q.append((nx, ny))
    # componentes conectados de primer plano; descartar restos pequenos de iconos vecinos
    comp = [[-1]*w for _ in range(h)]
    sizes = []
    for sy in range(h):
        for sx in range(w):
            if bg[sy][sx] or comp[sy][sx] != -1:
                continue
            idx = len(sizes); n = 0
            qq = deque([(sx, sy)]); comp[sy][sx] = idx
            while qq:
                x, y = qq.popleft(); n += 1
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1)):
                    nx, ny = x+dx, y+dy
                    if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and comp[ny][nx] == -1:
                        comp[ny][nx] = idx; qq.append((nx, ny))
            sizes.append(n)
    biggest = max(sizes)
    keep = {i for i, n in enumerate(sizes) if n >= biggest * 0.08}
    rgba = Image.new("RGBA", (w, h))
    rp = rgba.load()
    for y in range(h):
        for x in range(w):
            rp[x, y] = (0, 0, 0, 0) if (bg[y][x] or comp[y][x] not in keep) else px[x, y] + (255,)
    bbox = rgba.getbbox()
    icon = rgba.crop(bbox)
    side = max(icon.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(icon, ((side-icon.size[0])//2, (side-icon.size[1])//2))
    sq.save(os.path.join(OUT, f"{name}_src.png"))
    for s in (48, 32, 16):
        sq.resize((s, s), Image.LANCZOS).save(os.path.join(OUT, f"{name}_{s}.png"))
    print(name, bbox, side)
