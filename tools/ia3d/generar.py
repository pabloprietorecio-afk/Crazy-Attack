"""Experimento (5 dic): imagen -> modelo 3D texturizado en Spaces públicos de Hugging Face.
1) TRELLIS.2 (Microsoft, MIT); 2) TRELLIS (comunidad, MIT). Lo corre .github/workflows/ia3d.yml,
porque el entorno de Claude no llega a *.hf.space. Con el secreto HF_TOKEN usa esa cuenta.

Uso: python generar.py entrada.png salida.glb [semilla]
"""
import os
import shutil
import sys
import time

from gradio_client import Client, handle_file

src, dst = sys.argv[1], sys.argv[2]
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 7
token = os.environ.get("HF_TOKEN") or None


def _path(x):
    if isinstance(x, (list, tuple)):
        x = x[0]
    if isinstance(x, dict):
        x = x.get("value") or x.get("path") or x.get("name")
    return x


def trellis2():
    c = Client("microsoft/TRELLIS.2", token=token, verbose=False)
    c.predict(api_name="/start_session")
    img = _path(c.predict(handle_file(src), api_name="/preprocess_image"))
    shutil.copy(img, dst.replace(".glb", "_sin_fondo.png"))
    return _path(c.predict(handle_file(img), seed, "1024", 7.5, 0.7, 12, 5.0, 7.5, 0.5, 12, 3.0,
                           1.0, 0.0, 12, 3.0, 150000, 2048, api_name="/generate_glb"))


def trellis1():
    c = Client("trellis-community/TRELLIS", token=token, verbose=False)
    try:
        c.predict(api_name="/start_session")  # crea la carpeta de la sesión (la web lo hace al cargar)
    except Exception as e:  # noqa: BLE001
        print("start_session:", repr(e)[:200], flush=True)
    img = _path(c.predict(handle_file(src), api_name="/preprocess_image"))
    shutil.copy(img, dst.replace(".glb", "_sin_fondo.png"))
    r = c.predict(image=handle_file(img), multiimages=[], seed=seed, ss_guidance_strength=7.5,
                  ss_sampling_steps=12, slat_guidance_strength=3.0, slat_sampling_steps=12,
                  multiimage_algo="stochastic", mesh_simplify=0.9, texture_size=2048,
                  api_name="/generate_and_extract_glb")
    print("respuesta:", r, flush=True)
    # (estado, vídeo, modelo, descarga): el .glb es el último que acaba en .glb
    for x in reversed(r if isinstance(r, (list, tuple)) else [r]):
        p = _path(x)
        if isinstance(p, str) and p.endswith(".glb"):
            return p
    raise RuntimeError("sin .glb en la respuesta")


last = None
orden = (("TRELLIS.2", trellis2), ("TRELLIS", trellis1)) if token else (("TRELLIS", trellis1),)
for nombre, fn in orden:
    for intento in range(2):
        try:
            print(f"== {nombre}, intento {intento + 1}", flush=True)
            glb = fn()
            shutil.copy(glb, dst)
            open(dst + ".txt", "w").write(f"{nombre} semilla {seed}\n")
            print("OK", nombre, dst, os.path.getsize(dst), flush=True)
            sys.exit(0)
        except Exception as e:  # noqa: BLE001
            last = e
            print("fallo:", repr(e)[:600], flush=True)
            if "GPU duration" in repr(e):
                break
            if "quota" in repr(e).lower():
                print("cuota de GPU agotada por hoy", flush=True)
                sys.exit(1)
            time.sleep(20)
print("sin modelo:", repr(last))
sys.exit(1)
