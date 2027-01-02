"""Folha de prévia dos itens do Construir (só geometria e cor, sem Roblox).

Uso:
  lune run tools/model-preview/dump -- pecas.json id1 +id2 ...
  python3 tools/model-preview/render.py pecas.json folha.png ["Título"]

Vista de frente (+Z), por cima e pela direita. Não mostra textura, sombra nem
luz do Roblox: serve para conferir forma, encaixe e proporção.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

CELL_W, CELL_H, LABEL, COLS, SS = 460, 380, 56, 5, 2
YAW, PITCH = np.radians(32), np.radians(24)
RIGHT = np.array([np.cos(YAW), 0, -np.sin(YAW)])
EYE = np.array([np.sin(YAW) * np.cos(PITCH), np.sin(PITCH), np.cos(YAW) * np.cos(PITCH)])
UP = np.cross(EYE, RIGHT)
VIEW = np.stack([RIGHT, UP, EYE])
SUN = np.array([0.35, 0.8, 0.5])
SUN = SUN / np.linalg.norm(SUN)


def faces(part):
    """Quadriláteros (4 cantos, normal) da peça no mundo."""
    h = np.array(part["s"]) / 2
    rot = np.array([part["x"], part["y"], part["z"]]).T
    pos = np.array(part["p"])
    quads = []
    if part["k"] == "Cylinder":  # deitado no eixo X
        r, n = min(h[1], h[2]), 20
        a = np.linspace(0, 2 * np.pi, n + 1)
        ring = np.stack([np.cos(a) * r, np.sin(a) * r], 1)
        for i in range(n):
            (y0, z0), (y1, z1) = ring[i], ring[i + 1]
            quads.append([[-h[0], y0, z0], [h[0], y0, z0], [h[0], y1, z1], [-h[0], y1, z1]])
            for x in (-h[0], h[0]):
                quads.append([[x, 0, 0], [x, y0, z0], [x, y1, z1], [x, 0, 0]])
    elif part["k"] == "Ball":
        r, n = min(h), 12
        at = lambda i, j: [
            r * np.sin(np.pi * i / n) * np.cos(2 * np.pi * j / n),
            r * np.cos(np.pi * i / n),
            r * np.sin(np.pi * i / n) * np.sin(2 * np.pi * j / n),
        ]
        for i in range(n):
            for j in range(n):
                quads.append([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)])
    else:
        for axis in range(3):
            u, v = [k for k in range(3) if k != axis]
            for s in (-1, 1):
                q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    c = [0, 0, 0]
                    c[axis], c[u], c[v] = s * h[axis], a * h[u], b * h[v]
                    q.append(c)
                quads.append(q)
    for q in quads:
        q = np.array(q, float)
        n = np.cross(q[1] - q[0], q[2] - q[1])
        if np.linalg.norm(n) < 1e-9:
            continue
        mid = q.mean(0)
        if part["k"] != "Cylinder" or abs(n[0]) < 1e-9:
            outward = mid
        else:
            outward = np.array([mid[0], 0, 0])
        if n @ outward < 0:
            n = -n
        yield q @ rot.T + pos, rot @ (n / np.linalg.norm(n))


LOGO_STEPS = 72


def logo(part):
    """A logomarca sobre a face da marca, em quadradinhos coloridos."""
    path = Path(__file__).parents[2] / "branding" / part["brand"] / "logo-original.png"
    if not path.exists():
        return
    h = np.array(part["s"]) / 2
    rot = np.array([part["x"], part["y"], part["z"]]).T
    side = -1 if part.get("back") else 1
    half = min(h[0], h[1])
    image = Image.open(path).convert("RGB").resize((LOGO_STEPS, LOGO_STEPS), Image.LANCZOS)
    pixels = np.asarray(image) / 255
    step = 2 * half / LOGO_STEPS
    z = side * (h[2] + 0.004)
    for r in range(LOGO_STEPS):
        for c in range(LOGO_STEPS):
            if pixels[r, c].min() > 0.97:
                continue
            x, y = (-half + c * step) * side, half - r * step
            q = [[x, y, z], [x + step * side, y, z], [x + step * side, y - step, z], [x, y - step, z]]
            yield np.array(q) @ rot.T + np.array(part["p"]), rot @ np.array([0, 0, side]), pixels[r, c]


def triangle(img, depth, pts, color, alpha):
    x, y = pts[:, 0], pts[:, 1]
    x0, x1 = max(int(x.min()), 0), min(int(x.max()) + 1, img.shape[1] - 1)
    y0, y1 = max(int(y.min()), 0), min(int(y.max()) + 1, img.shape[0] - 1)
    area = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
    if x1 < x0 or y1 < y0 or abs(area) < 1e-9:
        return
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    b = ((x[2] - x[1]) * (gy - y[1]) - (y[2] - y[1]) * (gx - x[1])) / area
    c = ((x[0] - x[2]) * (gy - y[2]) - (y[0] - y[2]) * (gx - x[2])) / area
    a = 1 - b - c
    z = b * pts[0, 2] + c * pts[1, 2] + a * pts[2, 2]
    win = depth[y0 : y1 + 1, x0 : x1 + 1]
    hit = (a >= 0) & (b >= 0) & (c >= 0) & (z > win)
    view = img[y0 : y1 + 1, x0 : x1 + 1]
    view[hit] = view[hit] * (1 - alpha) + np.array(color) * 255 * alpha
    if alpha == 1:
        win[hit] = z[hit]


def draw(item):
    w, h = CELL_W * SS, (CELL_H - LABEL) * SS
    img = np.full((h, w, 3), (236, 239, 243), float)
    depth = np.full((h, w), -1e9)
    solid, clear = [], []
    for part in item["parts"]:
        for quad, n in faces(part):
            if n @ EYE <= 0:
                continue
            light = 1 if part["neon"] else 0.55 + 0.45 * max(n @ SUN, 0)
            entry = (quad @ VIEW.T, np.array(part["c"]) * light, 1 - part["t"])
            (solid if part["t"] == 0 else clear).append(entry)
        if part.get("brand"):
            for quad, n, color in logo(part):
                if n @ EYE > 0:
                    solid.append((quad @ VIEW.T, color, 1))
    pts = np.concatenate([q for q, _, _ in solid + clear])
    a, d = item["w"] / 2, item["d"] / 2
    low = min(0, *(p["p"][1] for p in item["parts"]))
    lift = low if low < 0 else (0 if pts[:, 1].min() < 6 else None)
    ground = np.array([[-a, 0, -d], [a, 0, -d], [a, 0, d], [-a, 0, d]], float)
    if min(p["p"][1] for p in item["parts"]) > 6:  # peça de teto: sem piso
        lift = None
    if lift is not None:
        pts = np.concatenate([pts, ground @ VIEW.T])
    lo, hi = pts.min(0), pts.max(0)
    k = min(w * 0.88 / (hi[0] - lo[0]), h * 0.88 / (hi[1] - lo[1]), (30 if item["w"] > 2 else 200) * SS)
    mid = (lo + hi) / 2

    def screen(q):
        return np.stack(
            [w / 2 + (q[:, 0] - mid[0]) * k, h / 2 - (q[:, 1] - mid[1]) * k, q[:, 2]], 1
        )

    if lift is not None:
        solid.insert(0, (ground @ VIEW.T, np.array([0.8, 0.82, 0.85]), 1))
    clear.sort(key=lambda e: e[0][:, 2].mean())
    for quad, color, alpha in solid + clear:
        q = screen(quad)
        triangle(img, depth, q[[0, 1, 2]], color, alpha)
        triangle(img, depth, q[[0, 2, 3]], color, alpha)
    out = Image.fromarray(img.clip(0, 255).astype("uint8"))
    return out.resize((CELL_W, CELL_H - LABEL), Image.LANCZOS)


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    try:
        return ImageFont.truetype(name, size)
    except OSError:
        return ImageFont.load_default()


def main():
    items = json.load(open(sys.argv[1]))
    title = sys.argv[3] if len(sys.argv) > 3 else None
    top = 64 if title else 0
    rows = -(-len(items) // COLS)
    sheet = Image.new("RGB", (COLS * CELL_W, top + rows * CELL_H), "white")
    pen = ImageDraw.Draw(sheet)
    if title:
        pen.text((20, 16), title, "#1b2436", font(28, True))
    for i, item in enumerate(items):
        x, y = i % COLS * CELL_W, top + i // COLS * CELL_H
        sheet.paste(draw(item), (x, y))
        pen.text((x + 14, y + CELL_H - LABEL + 6), item["name"], "#1b2436", font(17, True))
        price = f"${item['price']:,}".replace(",", ".")
        pen.text((x + 14, y + CELL_H - LABEL + 29), price, "#5b6577", font(15))
        pen.rectangle((x, y, x + CELL_W - 1, y + CELL_H - 1), outline="#d3d8e0")
    sheet.save(sys.argv[2])


if __name__ == "__main__":
    main()
