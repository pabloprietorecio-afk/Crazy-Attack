"""Pasa a 3D los personajes de lote.txt que aún no tienen modelo (ver generar.py).
Uso: python generar_lote.py [semilla]"""
import os
import subprocess
import sys

here = os.path.dirname(os.path.abspath(__file__))
seed = sys.argv[1] if len(sys.argv) > 1 else "7"
fallos = 0
for linea in open(os.path.join(here, "lote.txt")):
    n = linea.split("#")[0].strip()
    if not n:
        continue
    dst = os.path.join("modelos_ia", n + ".glb")
    if os.path.exists(dst):
        print("ya está:", n, flush=True)
        continue
    r = subprocess.run([sys.executable, os.path.join(here, "generar.py"), os.path.join(here, n + ".png"), dst, seed])
    if r.returncode != 0:
        fallos += 1
        print("sin modelo:", n, "(¿cuota de GPU agotada?)", flush=True)
        break
sys.exit(0)
