#!/usr/bin/env python3
"""Textos del juego que aún no están en idiomas/textos.csv (6 dic).

Uso: python3 tools/idiomas_faltan.py   (desde la raíz del repo)
Saca cada cadena entre comillas de scripts/*.gd que parezca texto para el jugador y no tenga fila
en la tabla. Es orientativo: también salen claves internas con mayúsculas (nombres de nodos,
buses de audio...), que no hace falta traducir. Lo que sí sea texto se añade como fila nueva
(español en «keys» y en «es», y una columna por idioma).
"""
import csv, glob, re

SKIP_LINE = re.compile(r'print|push_warning|push_error|CA_DEBUG')
SKIP_FILES = ("oso_data.gd", "oso_splash.gd", "idioma.gd", "sfx.gd")
# la marca no se traduce
IGNORE = {"CRAZY", "ATTACK", "CRAZY\nATTACK", "TOY\nSOLDIER Z", "%d FPS"}


def keys():
    with open("idiomas/textos.csv", encoding="utf-8", newline="") as f:
        return {row[0] for row in csv.reader(f)}


def candidates():
    out = {}
    for f in sorted(glob.glob("scripts/*.gd")):
        if f.endswith(SKIP_FILES):
            continue
        for i, line in enumerate(open(f, encoding="utf-8"), 1):
            if line.strip().startswith("#") or SKIP_LINE.search(line):
                continue
            for m in re.findall(r'"((?:[^"\\]|\\.)*)"', line):
                m = m.replace("\\n", "\n")
                if not re.search(r"[A-ZÁÉÍÓÚÑ¡¿]", m) and " " not in m:
                    continue
                if re.fullmatch(r"[A-Za-z0-9_/.%:\-]+", m) and not m.isupper():
                    continue   # identificadores (hb_batidoL, Master...)
                if re.fullmatch(r"#?[0-9A-Fa-f]{6,8}", m) or m.startswith(("res://", "user://")):
                    continue
                if not re.search(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]{2,}", m):
                    continue   # formatos sin palabras («%s -%d», «+%d»)
                out.setdefault(m, "%s:%d" % (f, i))
    return out


if __name__ == "__main__":
    k = keys()
    miss = {s: w for s, w in candidates().items() if s not in k and s not in IGNORE}
    for s, w in miss.items():
        print("%-40s %r" % (w, s))
    print("%d textos sin traducir" % len(miss))
