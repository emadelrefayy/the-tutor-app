#!/usr/bin/env python3
"""عيّنة Liquid Glass — نسخة ٢ (ملاحظات المراجعة ٢٣/١٢).

    python3 tool/icons/make_liquid_v2.py /downloads/icons_liquid22

اللي اتغيّر عن النسخة الأولى:
- صبغة اللون جوه الزجاج أقوى (٧٨ → ١١٨) عشان الأيقونة تفضل مقروءة على ٦٤ بكسل.
- أيقونة الدين: مصحف مقفول بحزام واضح (فجوة الحزام + إبزيم).
- الرمز أكبر شوية (0.60 → 0.66).

الستايل: زجاج شفاف — الخلفية بتعدّي من وراه مع بلور، ريم لايت رفيع على
الحواف، تدرّج داخلي ناعم، ولمعة صغيرة. الرمز أبيض بارز فوق الزجاج.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S = 512
SS = 2
N = S * SS
AR = "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf"
AR_R = "/downloads/exam_night/assets/fonts/Tajawal-Regular.ttf"
EN = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def scene(size, light=(124, 138, 168), dark=(58, 66, 92)):
    """خلفية متوسطة: مش فاتحة ولا غامقة، عشان الشفافية تبان."""
    small = 128
    g = Image.new('RGB', (small, small))
    px = g.load()
    for y in range(small):
        for x in range(small):
            t = (x + y) / (2 * (small - 1))
            px[x, y] = tuple(int(light[i] + (dark[i] - light[i]) * t) for i in range(3))
    g = g.resize((size, size), Image.BICUBIC).convert('RGBA')
    blobs = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(blobs)
    for (cx, cy, r, col) in ((0.18, 0.22, 0.30, (96, 226, 212, 150)),
                             (0.82, 0.30, 0.26, (255, 190, 96, 140)),
                             (0.70, 0.82, 0.30, (150, 170, 255, 150)),
                             (0.22, 0.78, 0.22, (255, 150, 190, 120))):
        d.ellipse([size * (cx - r), size * (cy - r), size * (cx + r), size * (cy + r)], fill=col)
    blobs = blobs.filter(ImageFilter.GaussianBlur(size * 0.06))
    return Image.alpha_composite(g, blobs)


def rmask(size, radius_frac=0.24):
    m = Image.new('L', (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size - 1, size - 1],
                                        radius=int(size * radius_frac), fill=255)
    return m


def glyph_text(txt, font, size_px):
    img = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    f = ImageFont.truetype(font, size_px * SS)
    d = ImageDraw.Draw(img)
    box = d.textbbox((0, 0), txt, font=f)
    d.text(((N - (box[2] - box[0])) / 2 - box[0], (N - (box[3] - box[1])) / 2 - box[1]),
           txt, font=f, fill=(255, 255, 255, 255))
    return img


def glyph_shape(fn):
    img = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    fn(ImageDraw.Draw(img), (255, 255, 255, 255))
    return img


def fit(glyph, scale):
    bbox = glyph.split()[3].getbbox()
    g = glyph.crop(bbox)
    w, h = g.size
    s = min(N * scale / w, N * scale / h)
    g = g.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    pad = int(N * 0.04)
    canvas = Image.new('RGBA', (g.width + pad * 2, g.height + pad * 2), (0, 0, 0, 0))
    canvas.alpha_composite(g, (pad, pad))
    return canvas


def glass_icon(bg, tint, glyph):
    """أيقونة زجاج: بلور للخلفية + صبغة خفيفة + ريم لايت + تدرّج داخلي + لمعة."""
    mask = rmask(N)
    behind = bg.filter(ImageFilter.GaussianBlur(N * 0.035))
    behind.putalpha(Image.composite(behind.split()[3], Image.new('L', (N, N), 0), mask))

    tint_layer = Image.new('RGBA', (N, N), tint + (118,))
    tint_layer.putalpha(Image.composite(tint_layer.split()[3], Image.new('L', (N, N), 0), mask))
    glass = Image.alpha_composite(behind, tint_layer)

    inner = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(inner)
    d.ellipse([-N * 0.25, -N * 0.75, N * 1.25, N * 0.45], fill=(255, 255, 255, 70))
    d.ellipse([-N * 0.25, N * 0.55, N * 1.25, N * 1.45], fill=(10, 16, 40, 60))
    inner = inner.filter(ImageFilter.GaussianBlur(N * 0.06))
    inner.putalpha(Image.composite(inner.split()[3], Image.new('L', (N, N), 0), mask))
    glass = Image.alpha_composite(glass, inner)

    rim = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle([N * 0.008, N * 0.008, N * 0.992, N * 0.992],
                         radius=int(N * 0.238), outline=(255, 255, 255, 200),
                         width=int(N * 0.010))
    rim = rim.filter(ImageFilter.GaussianBlur(N * 0.004))
    fade = Image.new('L', (N, N), 0)
    ImageDraw.Draw(fade).ellipse([-N * 0.2, -N * 0.6, N * 1.2, N * 0.9], fill=255)
    fade = fade.filter(ImageFilter.GaussianBlur(N * 0.08))
    rim_a = rim.split()[3]
    rim.putalpha(Image.composite(rim_a, Image.eval(rim_a, lambda v: int(v * 0.45)), fade))
    glass = Image.alpha_composite(glass, rim)

    spec = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(spec).ellipse([N * 0.14, N * 0.05, N * 0.52, N * 0.22],
                                 fill=(255, 255, 255, 150))
    spec = spec.filter(ImageFilter.GaussianBlur(N * 0.018))
    glass = Image.alpha_composite(glass, spec)

    sh = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([N * 0.05, N * 0.09, N * 0.95, N * 0.97],
                                         radius=int(N * 0.22), fill=(8, 12, 28, 80))
    sh = sh.filter(ImageFilter.GaussianBlur(N * 0.04))
    out = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    out = Image.alpha_composite(out, sh)
    out = Image.alpha_composite(out, glass)

    g = fit(glyph, 0.66)
    gx, gy = (N - g.width) // 2, (N - g.height) // 2
    shad = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    shad.alpha_composite(g, (gx, gy + int(N * 0.012)))
    shad = shad.filter(ImageFilter.GaussianBlur(N * 0.012))
    shad.putalpha(Image.eval(shad.split()[3], lambda v: int(v * 0.55)))
    out = Image.alpha_composite(out, shad)
    out.alpha_composite(g, (gx, gy))
    return out


def mushaf(d, c):
    lw = int(24 * SS)
    x0, y0, x1, y1 = 0.24 * N, 0.40 * N, 0.76 * N, 0.80 * N
    d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.03), outline=c, width=lw)
    d.line([(x0 + (x1 - x0) * 0.16, y0), (x0 + (x1 - x0) * 0.16, y1)], fill=c, width=lw)
    bx = x0 + (x1 - x0) * 0.60
    d.polygon([(bx, y0), (bx + N * 0.085, y0), (bx + N * 0.085, y0 + N * 0.15),
               (bx + N * 0.042, y0 + N * 0.10), (bx, y0 + N * 0.15)], fill=c)


def crescent(d, c, cx=0.5, cy=0.26, r=0.13):
    cx, cy, r = cx * N, cy * N, r * N
    big = Image.new('L', (N, N), 0)
    ImageDraw.Draw(big).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    small = Image.new('L', (N, N), 0)
    rr = r * 0.86
    ImageDraw.Draw(small).ellipse([cx - rr + r * 0.34, cy - rr, cx + rr + r * 0.34, cy + rr], fill=255)
    ring = Image.composite(big, Image.new('L', (N, N), 0), Image.eval(small, lambda v: 255 - v))
    d.bitmap((0, 0), ring, fill=c)


def flask(d, c):
    lw = int(24 * SS)
    neck_w = N * 0.15
    top_y, body_y = 0.26 * N, 0.48 * N
    left, right = 0.26 * N, 0.74 * N
    d.line([(N * 0.5 - neck_w / 2, top_y), (N * 0.5 - neck_w / 2, body_y)], fill=c, width=lw)
    d.line([(N * 0.5 + neck_w / 2, top_y), (N * 0.5 + neck_w / 2, body_y)], fill=c, width=lw)
    d.line([(N * 0.5 - neck_w / 2, top_y), (N * 0.5 + neck_w / 2, top_y)], fill=c, width=lw)
    d.polygon([(N * 0.5 - neck_w / 2, body_y), (left, 0.78 * N),
               (right, 0.78 * N), (N * 0.5 + neck_w / 2, body_y)], outline=c, width=lw)
    d.line([(left, 0.78 * N), (right, 0.78 * N)], fill=c, width=lw)
    for (x, y, r) in ((0.42, 0.64, 0.028), (0.56, 0.69, 0.020)):
        d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)


def _religion():
    """مصحف مقفول: غلاف مليان + كعب على الشمال + هلال محفور في الغلاف.

    من غير هلال فوق الكتاب (كان بيبان زي علم) ومن غير حزام عريض (كان بيبان
    حرف H). الهلال محفور جوه الغلاف، فالرمز يفضل مقروء على ٦٤ بكسل.
    """
    m = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(m)
    x0, y0, x1, y1 = 0.22 * N, 0.22 * N, 0.78 * N, 0.82 * N
    d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.055), fill=255)
    # كعب الكتاب: فجوة رفيعة على الشمال
    d.rectangle([x0 + N * 0.060, y0, x0 + N * 0.092, y1], fill=0)
    # الهلال المحفور (سميك شوية عشان يبان على ٦٤ بكسل)
    cx, cy, r = 0.545 * N, 0.50 * N, 0.185 * N
    big = Image.new('L', (N, N), 0)
    ImageDraw.Draw(big).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    inner = Image.new('L', (N, N), 0)
    rr = r * 0.70
    ImageDraw.Draw(inner).ellipse([cx - rr + r * 0.42, cy - rr, cx + rr + r * 0.42, cy + rr], fill=255)
    crescent_mask = Image.composite(big, Image.new('L', (N, N), 0),
                                    Image.eval(inner, lambda v: 255 - v))
    m = ImageChops.subtract(m, crescent_mask)
    white = Image.new('RGBA', (N, N), (255, 255, 255, 255))
    white.putalpha(m)
    return white


ITEMS = [
    ('arabic', 'عربي', (24, 190, 200), lambda: glyph_text('أ ب', AR, 220)),
    ('islamic', 'دين', (40, 180, 120), lambda: _religion()),
    ('math', 'رياضيات', (60, 120, 240), lambda: glyph_text('+ −', EN, 240)),
    ('science', 'علوم', (235, 150, 40), lambda: glyph_shape(flask)),
]


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    bg = scene(N)
    for key, label, tint, mk in ITEMS:
        img = glass_icon(bg, tint, mk())
        img.resize((S, S), Image.LANCZOS).save(os.path.join(outdir, key + '.png'))
        print('wrote', os.path.join(outdir, key + '.png'))

    W, H = 1400, 760
    sheet = Image.new('RGB', (W, H), (30, 34, 46))
    sbg = scene(W).resize((W, W), Image.BICUBIC).crop((0, 0, W, H))
    sheet.paste(sbg.convert('RGB'), (0, 0))
    d = ImageDraw.Draw(sheet)
    f_t = ImageFont.truetype(AR, 40)
    f_l = ImageFont.truetype(AR, 30)
    f_s = ImageFont.truetype(AR_R, 22)
    d.text((W / 2, 46), 'عيّنة Liquid Glass — نسخة ٢ (للمقارنة)', font=f_t,
           fill=(255, 255, 255), anchor='mm')
    step = W / 4
    for i, (key, label, tint, mk) in enumerate(ITEMS):
        img = Image.open(os.path.join(outdir, key + '.png')).convert('RGBA')
        big = img.resize((240, 240), Image.LANCZOS)
        cx = step * i + step / 2
        sheet.paste(big, (int(cx - 120), 140), big)
        sm = img.resize((64, 64), Image.LANCZOS)
        sheet.paste(sm, (int(cx - 32), 420), sm)
        d.text((cx, 520), label, font=f_l, fill=(255, 255, 255), anchor='mm')
        d.text((cx, 566), 'فوق: ٦٤ بكسل', font=f_s, fill=(235, 240, 250), anchor='mm')
    d.text((W / 2, 650), 'الخلفية بتعدّي من ورا الزجاج مع بلور + ريم لايت رفيع + صبغة لون أقوى للوضوح',
           font=f_s, fill=(230, 236, 246), anchor='mm')
    sheet.save(os.path.join(outdir, 'sheet.png'))
    print('wrote', os.path.join(outdir, 'sheet.png'))


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '/downloads/icons_liquid2')
