#!/usr/bin/env python3
"""Convierte un vídeo (o imagen) de PixVerse con fondo liso en una hoja de sprites para el juego.

Uso:
  python3 tools/video_to_sprites.py VIDEO SALIDA_SIN_EXTENSION [--frames 16] [--height 256]
                                     [--key ff00ff] [--start 0] [--end 0] [--loop]

- Saca --frames fotogramas repartidos entre --start y --end (segundos; 0 = hasta el final).
- Quita el fondo por color (--key; por defecto el color de las esquinas) y limpia el halo.
- Recorta todos los fotogramas con el mismo marco (los pies no bailan) y los escala a --height.
- Escribe SALIDA.png (rejilla de fotogramas) y SALIDA.json (columnas, filas, fps, tamaño).
"""
import argparse, json, os, subprocess, sys, tempfile
from PIL import Image, ImageFilter

def frames_from(path, n, start, end, tmp):
    if path.lower().endswith(('.png', '.jpg', '.jpeg', '.webp')):
        return [Image.open(path).convert('RGB')], 1.0
    dur = float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                                         '-of', 'default=nw=1:nk=1', path]).decode().strip())
    end = end if end > 0 else dur
    span = max(end - start, 0.1)
    out = []
    for i in range(n):
        ts = start + span * i / n
        f = os.path.join(tmp, f'f{i:03d}.png')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{ts:.3f}', '-i', path, '-frames:v', '1', f], check=True)
        out.append(Image.open(f).convert('RGB'))
    return out, n / span

def key_out(img, key, tol=0.16, soft=0.10):
    """Quita el fondo: solo los píxeles parecidos al color de fondo y conectados con el borde
    (así no se borran zonas claras del personaje, como el relleno)."""
    from collections import deque
    kr, kg, kb = key
    px = img.load()
    w, h = img.size
    dist = [[0.0] * w for _ in range(h)]
    for y in range(h):
        row = dist[y]
        for x in range(w):
            r, g, b = px[x, y]
            row[x] = (((r - kr) ** 2 + (g - kg) ** 2 + (b - kb) ** 2) ** 0.5) / 441.7
    bg = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if dist[y][x] < tol + soft and not bg[y][x]:
                bg[y][x] = True; q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if dist[y][x] < tol + soft and not bg[y][x]:
                bg[y][x] = True; q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx] and dist[ny][nx] < tol + soft:
                bg[ny][nx] = True; q.append((nx, ny))
    out = Image.new('RGBA', (w, h))
    po = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            d = dist[y][x]
            if bg[y][x]:
                a = 0 if d < tol else int(255 * (d - tol) / soft)
            else:
                a = 255
            if 0 < a < 255 and key == (255, 0, 255):
                m = min(r, b) - g
                if m > 0:
                    r, b = r - m // 2, b - m // 2
            po[x, y] = (r, g, b, a)
    return out


def key_magenta(img, lo=8, hi=24):
    """Fondo rosa o magenta (aunque tenga degradado o suelo): se mide cuánto domina el
    rojo-azul sobre el verde. El pelo, el relleno y los ojos del oso no cumplen eso."""
    px = img.load()
    w, h = img.size
    out = Image.new('RGBA', (w, h))
    po = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            m = min(r, b) - g
            a = 255 if m <= lo else (0 if m >= hi else int(255 * (hi - m) / (hi - lo)))
            if 0 < a < 255:
                r, b = r - max(m, 0) // 2, b - max(m, 0) // 2
            po[x, y] = (max(r, 0), g, max(b, 0), a)
    a = out.getchannel('A').filter(ImageFilter.MedianFilter(3))
    out.putalpha(a)
    return out


def key_green(img, lo=10, hi=40):
    """Fondo verde de croma: se mide cuánto domina el verde sobre rojo y azul."""
    px = img.load()
    w, h = img.size
    out = Image.new('RGBA', (w, h))
    po = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            m = g - max(r, b)
            a = 255 if m <= lo else (0 if m >= hi else int(255 * (hi - m) / (hi - lo)))
            if a < 255:
                g = min(g, max(r, b))  # quita el reflejo verde del borde
            po[x, y] = (r, g, b, a)
    a = out.getchannel('A').filter(ImageFilter.MedianFilter(3))
    out.putalpha(a)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src'); ap.add_argument('out')
    ap.add_argument('--frames', type=int, default=16)
    ap.add_argument('--height', type=int, default=256)
    ap.add_argument('--key', default='')
    ap.add_argument('--start', type=float, default=0.0)
    ap.add_argument('--end', type=float, default=0.0)
    ap.add_argument('--work', type=int, default=360, help='altura de trabajo antes de quitar el fondo')
    ap.add_argument('--tol', type=float, default=0.16)
    ap.add_argument('--magenta', action='store_true', help='fondo rosa/magenta con degradado')
    ap.add_argument('--green', action='store_true', help='fondo verde de croma')
    ap.add_argument('--crop', default='', help='x0,y0,x1,y1 en fracciones del fotograma (quita marcas de agua)')
    ap.add_argument('--blank', default='', help='x0,y0,x1,y1 (fracciones, tras el recorte) que se vuelven transparentes: marca de agua')
    ap.add_argument('--keypx', default='', help='x,y del píxel que da el color de fondo')
    a = ap.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        frames, fps = frames_from(a.src, a.frames, a.start, a.end, tmp)
        if a.crop:
            c = [float(v) for v in a.crop.split(',')]
            frames = [f.crop((int(c[0] * f.width), int(c[1] * f.height), int(c[2] * f.width), int(c[3] * f.height))) for f in frames]
        frames = [f.resize((max(1, f.width * a.work // f.height), a.work), Image.LANCZOS) for f in frames]
        if a.keypx:
            kx, ky = [int(v) for v in a.keypx.split(',')]
            key = frames[0].getpixel((kx, ky))
        elif a.key:
            key = tuple(int(a.key[i:i + 2], 16) for i in (0, 2, 4))
        else:
            f0 = frames[0]
            cs = [f0.getpixel((2, 2)), f0.getpixel((f0.width - 3, 2)), f0.getpixel((2, f0.height - 3)), f0.getpixel((f0.width - 3, f0.height - 3))]
            key = tuple(sum(c[i] for c in cs) // 4 for i in range(3))
        cut = [key_magenta(f) if a.magenta else (key_green(f) if a.green else key_out(f, key, tol=a.tol)) for f in frames]
        if a.blank:
            bx = [float(v) for v in a.blank.split(',')]
            for c in cut:
                c.paste((0, 0, 0, 0), (int(bx[0] * c.width), int(bx[1] * c.height), int(bx[2] * c.width), int(bx[3] * c.height)))
        box = None
        for c in cut:
            bb = c.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
            if bb:
                box = bb if box is None else (min(box[0], bb[0]), min(box[1], bb[1]), max(box[2], bb[2]), max(box[3], bb[3]))
        if box is None:
            sys.exit('No se ha encontrado el personaje: revisa el color de fondo (--key).')
        cw, ch = box[2] - box[0], box[3] - box[1]
        fw = max(1, cw * a.height // ch)
        cells = [c.crop(box).resize((fw, a.height), Image.LANCZOS) for c in cut]
        cols = min(len(cells), max(1, 2048 // fw))
        rows = (len(cells) + cols - 1) // cols
        sheet = Image.new('RGBA', (cols * fw, rows * a.height), (0, 0, 0, 0))
        for i, c in enumerate(cells):
            sheet.paste(c, ((i % cols) * fw, (i // cols) * a.height))
        sheet.save(a.out + '.png', optimize=True)
        meta = {'frames': len(cells), 'cols': cols, 'rows': rows, 'w': fw, 'h': a.height, 'fps': round(fps, 2), 'key': '%02x%02x%02x' % key}
        json.dump(meta, open(a.out + '.json', 'w'))
        print('OK', a.out, meta)

if __name__ == '__main__':
    main()
