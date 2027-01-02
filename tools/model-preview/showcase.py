"""O que a câmera vê em cada ponto da Vitrine das marcas (70 graus, 16:9).

Uso:
  lune run tools/model-preview/showcase -- vitrine.json
  python3 tools/model-preview/showcase.py vitrine.json folha.png

Só forma e cor: sem rótulo, sem cliente e sem luz do Roblox.
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw

from render import faces

W, H, COLS, FOV = 480, 270, 4, np.radians(70)
data = json.load(open(sys.argv[1]))
quads = []
for part in data["parts"]:
    for f in faces(part):
        quads.append((np.array(f[0], float), np.array(part["c"])))

cams = data["cams"]
rows = -(-len(cams) // COLS)
sheet = Image.new("RGB", (W * COLS, (H + 22) * rows), "white")
draw = ImageDraw.Draw(sheet)
F = (H / 2) / np.tan(FOV / 2)
for n, cam in enumerate(cams):
    eye, to = np.array(cam["from"]), np.array(cam["to"])
    fwd = (to - eye) / np.linalg.norm(to - eye)
    right = np.cross(fwd, [0, 1, 0])
    right /= np.linalg.norm(right)
    view = np.stack([right, np.cross(right, fwd), fwd])
    depth = np.full((H, W), np.inf)
    img = np.full((H, W, 3), 225, np.uint8)
    for pts, color in quads:
        v = (view @ (pts - eye).T).T
        if v[:, 2].max() < 0.1:
            continue
        # Recorta no plano da frente.
        poly = []
        for a, b in zip(v, np.roll(v, -1, 0)):
            if a[2] >= 0.1:
                poly.append(a)
            if (a[2] >= 0.1) != (b[2] >= 0.1):
                poly.append(a + (b - a) * (0.1 - a[2]) / (b[2] - a[2]))
        poly = np.array(poly)
        if len(poly) < 3:
            continue
        sx, sy = W / 2 + F * poly[:, 0] / poly[:, 2], H / 2 - F * poly[:, 1] / poly[:, 2]
        x0, x1 = int(max(0, sx.min())), int(min(W, sx.max() + 1))
        y0, y1 = int(max(0, sy.min())), int(min(H, sy.max() + 1))
        if x0 >= x1 or y0 >= y1:
            continue
        normal = np.cross(v[1] - v[0], v[2] - v[0])
        size = np.linalg.norm(normal)
        if size < 1e-9:
            continue
        normal /= size
        mask = Image.new("1", (x1 - x0, y1 - y0))
        ImageDraw.Draw(mask).polygon([(a - x0, b - y0) for a, b in zip(sx, sy)], fill=1)
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        ray = normal[0] * (gx - W / 2) / F - normal[1] * (gy - H / 2) / F + normal[2]
        z = np.where(np.abs(ray) > 1e-9, (normal @ v[0]) / np.where(ray == 0, 1, ray), np.inf)
        hit = np.array(mask) & (z > 0.05) & (z < depth[y0:y1, x0:x1])
        depth[y0:y1, x0:x1][hit] = z[hit]
        world = view.T @ normal
        shade = 0.62 + 0.38 * abs(world @ np.array([0.33, 0.77, 0.55]))
        img[y0:y1, x0:x1][hit] = np.clip(color * 255 * shade, 0, 255)
    at = (n % COLS * W, n // COLS * (H + 22))
    sheet.paste(Image.fromarray(img), (at[0], at[1] + 22))
    draw.text((at[0] + 6, at[1] + 5), f"{n + 1}. {cam['key']}", fill="black")
sheet.save(sys.argv[2])
