"""Genera el logo del título «TOY WAR Z»: letras de juguete con relieve 3D y la Z de tela cosida del icono.
Uso: python3 tools/gen_logo.py  (lee assets/ui/z_cosida.png y escribe assets/ui/logo_toywarz.png)"""
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
root = sys.argv[1] if len(sys.argv) > 1 else '.'
FONT = root + '/assets/fonts/LilitaOne-Regular.ttf'
Z = Image.open(root + '/assets/ui/z_cosida.png').convert('RGBA')
W, H = 1400, 700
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

toy = word('TOY', 210, (255, 236, 160), (232, 170, 50), 16, track=6)
war = word('WAR', 300, (255, 236, 160), (226, 150, 40), 22, track=4)
# sombra general
def shadow(img, off, blur=14, a=150):
    s = Image.new('RGBA', img.size, (0, 0, 0, 0))
    s.putalpha(img.getchannel('A').point(lambda p: p * a // 255))
    return s.filter(ImageFilter.GaussianBlur(blur)), off

zs = 640 / Z.height
z = Z.resize((int(Z.width * zs), 640), Image.LANCZOS).rotate(-6, Image.BICUBIC, expand=True)
items = [(toy.rotate(4, Image.BICUBIC, expand=True), (95, 10)), (war.rotate(-3, Image.BICUBIC, expand=True), (20, 245)), (z, (W - z.width - 5, (H - z.height) // 2 + 10))]
for img, pos in items:
    s, _ = shadow(img, pos)
    logo.alpha_composite(s, (pos[0] + 10, pos[1] + 16))
    logo.alpha_composite(img, pos)
logo = logo.crop(logo.getbbox())
logo.save(root + '/assets/ui/logo_toywarz.png', optimize=True)
print(logo.size)
