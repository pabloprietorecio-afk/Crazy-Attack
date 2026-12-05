"""Experimento (5 dic): imagen -> modelo 3D texturizado con TRELLIS.2 (Microsoft, licencia MIT)
en su Space público de Hugging Face. Lo corre .github/workflows/ia3d.yml, porque el entorno
de Claude no llega a *.hf.space.

Uso: python generar.py entrada.png salida.glb [semilla]
"""
import shutil
import sys
import time

from gradio_client import Client, handle_file

src, dst = sys.argv[1], sys.argv[2]
seed = int(sys.argv[3]) if len(sys.argv) > 3 else 7

SPACES = ["microsoft/TRELLIS.2"]
last = None
for space in SPACES:
    for intento in range(3):
        try:
            print(f"== {space}, intento {intento + 1}", flush=True)
            c = Client(space, verbose=False)
            c.view_api()
            img = c.predict(handle_file(src), api_name="/preprocess_image")
            print("recorte sin fondo:", img, flush=True)
            shutil.copy(img, dst.replace(".glb", "_sin_fondo.png"))
            glb = c.predict(
                handle_file(img), seed, "1024",
                7.5, 0.7, 12, 5.0,
                7.5, 0.5, 12, 3.0,
                1.0, 0.0, 12, 3.0,
                150000, 2048,
                api_name="/generate_glb",
            )
            print("glb:", glb, flush=True)
            path = glb if isinstance(glb, str) else (glb.get("value") or glb.get("path"))
            shutil.copy(path, dst)
            print("OK", dst, flush=True)
            sys.exit(0)
        except Exception as e:  # noqa: BLE001
            last = e
            print("fallo:", repr(e), flush=True)
            time.sleep(30)
print("sin modelo:", repr(last))
sys.exit(1)
