"""Saca la textura del .glb de TRELLIS y quita los brillos verdes y amarillos que vienen del
suelo iluminado de la imagen de referencia (el conejo no tiene nada verde): esos píxeles pasan
al color crema de las patas. Uso: python limpiar_textura.py modelo.glb salida.png"""
import sys

import numpy as np
import trimesh
from PIL import Image

s = trimesh.load(sys.argv[1])
g = list(s.geometry.values())[0]
im = g.visual.material.baseColorTexture.convert("RGB")
hsv = np.array(im.convert("HSV")).astype(np.float32)
rgb = np.array(im).astype(np.float32)
h = hsv[..., 0] * 360.0 / 255.0
sat = hsv[..., 1] / 255.0
# verde-amarillo saturado (45-160 grados) y naranja muy saturado (18-45, el reflejo del aro
# rojo en las patas); con borde suave según saturación
m = ((h > 45) & (h < 160)).astype(np.float32) * np.clip((sat - 0.25) / 0.25, 0, 1)
m = np.maximum(m, ((h > 18) & (h <= 45)).astype(np.float32) * np.clip((sat - 0.45) / 0.2, 0, 1))
crema = np.array([236, 222, 214], np.float32)
lum = rgb.mean(-1, keepdims=True) / 255.0
nuevo = crema * np.clip(0.55 + lum * 0.6, 0.5, 1.05)
out = rgb * (1 - m[..., None]) + nuevo * m[..., None]
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(sys.argv[2])
print("píxeles cambiados:", int((m > 0.5).sum()), "de", m.size)
