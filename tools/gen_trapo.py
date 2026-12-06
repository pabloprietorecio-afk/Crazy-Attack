"""Peluches de trapo de entrenamiento (6 dic): los osos y conejos zombis pasados a arpillera
cosida, para los minijuegos del cuartel. Sale de las hojas de sprites del juego (assets/toon)
a media resolución: assets/ui/entreno_trapo_oso.png y entreno_trapo_conejo.png (+ .json).

Uso: python3 tools/gen_trapo.py
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
SACK = Image.open(os.path.join(ROOT, "assets/tex/arpillera.png")).convert("RGB")


def rag(name):
    src = os.path.join(ROOT, "assets/toon/%s_walk" % name)
    meta = json.load(open(src + ".json"))
    im = Image.open(src + ".png").convert("RGBA")
    im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb, al = a[..., :3], a[..., 3:]
    lum = (rgb @ np.array([0.3, 0.59, 0.11]))[..., None]
    # arpillera en mosaico encima de la luz del dibujo
    tile = np.asarray(SACK.resize((256, 256))).astype(np.float32) / 255.0
    reps = (im.height // 256 + 1, im.width // 256 + 1, 1)
    sack = np.tile(tile, reps)[: im.height, : im.width]
    base = np.array([0.86, 0.74, 0.55])
    out = base * (0.35 + 0.95 * lum) * (0.75 + 0.5 * sack)
    # la tinta del contorno se queda oscura; los ojos rojos pasan a botones negros con cruz
    dark = lum < 0.12
    out[dark[..., 0]] = rgb[dark[..., 0]] * 0.9
    # la sangre y los ojos rojos pasan a remiendos de tela más oscura
    red = (rgb[..., 0] > 0.45) & (rgb[..., 1] < 0.4) & (rgb[..., 2] < 0.4)
    out[red] = out[red] * np.array([0.62, 0.5, 0.42])
    out = np.clip(out, 0, 1)
    res = np.concatenate([out, al], axis=-1)
    Image.fromarray((res * 255).astype(np.uint8)).save(os.path.join(ROOT, "assets/ui/entreno_trapo_%s.png" % name), optimize=True)
    m = dict(meta)
    m["w"] = meta["w"] // 2
    m["h"] = meta["h"] // 2
    json.dump(m, open(os.path.join(ROOT, "assets/ui/entreno_trapo_%s.json" % name), "w"))
    print(name, im.size)


for n in ("oso", "conejo"):
    rag(n)
