"""Genera el logo del título «TOY SOLDIER Z»: letras de juguete con relieve 3D y la Z de tela cosida del icono.
Uso: python3 tools/gen_logo.py  (lee assets/ui/z_cosida.png y escribe assets/ui/logo_toysoldierz.png)"""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
root = sys.argv[1] if len(sys.argv) > 1 else '.'
FONT = root + '/assets/fonts/LilitaOne-Regular.ttf'
Z = Image.open(root + '/assets/ui/z_cosida.png').convert('RGBA')
W, H = 1640, 700
logo = Image.new('RGBA', (W, H), (0, 0, 0, 0))

def word(txt, size, top, bottom, depth, track=0):
    f = ImageFont.truetype(FONT, size)
    # máscara de las letras (con espaciado propio)
    widths = [f.getbbox(c)[2] - f.getbbox(c)[0] for c in txt]
    tw = sum(widths) + track * (len(txt) - 1)
    asc = f.getbbox(txt)[3]
    pad = 60
    m = Image.new('L', (tw + pad * 2, asc + pad * 2), 0)
    d = ImageDraw.Draw(m)
    x = pad
    for c, w in zip(txt, widths):
        d.text((x - f.getbbox(c)[0], pad), c, font=f, fill=255)
        x += w + track
    m = m.crop(m.getbbox())
    mw, mh = m.size
    out = Image.new('RGBA', (mw + 40 + depth, mh + 40 + depth), (0, 0, 0, 0))
    o = (20, 20)
    stroke = m.filter(ImageFilter.MaxFilter(17))
    # relieve: la letra repetida hacia abajo y a la derecha, en tono oscuro
    for i in range(depth, 0, -1):
        k = i / depth
        col = (int(28 + 20 * (1 - k)), int(32 + 18 * (1 - k)), int(22 + 10 * (1 - k)), 255)
        out.paste(Image.new('RGBA', stroke.size, col), (o[0] - 8 + i, o[1] - 8 + i), stroke)
    out.paste(Image.new('RGBA', stroke.size, (24, 26, 18, 255)), (o[0] - 8, o[1] - 8), stroke)
    # relleno con degradado (arriba claro, abajo más oscuro)
    g = Image.new('RGBA', m.size)
    gd = ImageDraw.Draw(g)
    for y in range(mh):
        t = y / max(1, mh - 1)
        c = [int(top[j] * (1 - t) + bottom[j] * t) for j in range(3)]
        gd.line([(0, y), (mw, y)], fill=tuple(c) + (255,))
    # brillo de plástico en la parte de arriba
    hi = Image.new('L', m.size, 0)
    ImageDraw.Draw(hi).rectangle([0, 0, mw, int(mh * 0.38)], fill=70)
    hi = ImageChops.multiply(hi, m.filter(ImageFilter.MinFilter(9)))
    g = Image.composite(Image.new('RGBA', m.size, (255, 255, 255, 255)), g, hi)
    out.paste(g, o, m)
    # filo interior oscuro para que las letras parezcan moldeadas
    edge = ImageChops.subtract(m, m.filter(ImageFilter.MinFilter(7)))
    out.paste(Image.new('RGBA', m.size, (60, 50, 20, 255)), o, edge.point(lambda p: p * 0.55))
    return out

if __name__ == '__main__':
    toy = word('TOY', 210, (255, 236, 160), (232, 170, 50), 16, track=6)
    soldier = word('SOLDIER', 215, (255, 236, 160), (226, 150, 40), 22, track=3)
    z_height = 581
    z = Z.resize((round(Z.width * z_height / Z.height), z_height), Image.Resampling.LANCZOS)
    pieces = [(toy, (489, 196), 4), (soldier, (489, 420), -3), (z, (1245, 335), -6)]
    for img, center, angle in pieces:
        tilted = img.rotate(angle, Image.Resampling.BICUBIC, expand=True)
        position = (center[0] - tilted.width // 2, center[1] - tilted.height // 2)
        shadow = Image.new('RGBA', tilted.size)
        shadow.putalpha(tilted.getchannel('A').point(lambda alpha: alpha * 150 // 255))
        logo.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(14)), (position[0] + 10, position[1] + 16))
        logo.alpha_composite(tilted, position)
    bounds = logo.getbbox()
    logo = logo.crop(bounds)
    logo.save(root + '/assets/ui/logo_toysoldierz.png', optimize=True)
    print('LOGO_SIZE', logo.size)
    for img, center, angle in pieces:
        print('center', (center[0] - bounds[0], center[1] - bounds[1]), 'size', img.size, 'rot', -angle)
