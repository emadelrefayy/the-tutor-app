#!/usr/bin/env python3
"""نسخة ٥ — إضاءة 3D + طبقة gloss (طلب عماد ٢٣/١٢).

    python3 tool/icons/make_icons_v5.py /downloads/icons_v5

اللي اتغيّر عن v4 (الشكل زي ما هو، الرموز ما اتغيّرتش):
- ألوان أفتح وأكثر تشبّعًا (شيل الترابي والرمادي المزرق والأخضر الغامق).
- تدرّج قطري: أعلى شمال أفتح، أسفل يمين أغمق.
- الرمز نفسه بارز (bevel): حرف فاتح من أعلى شمال، حرف غامق من أسفل يمين.
- ظل خارجي خفيف تحت الأيقونة.
- غلاف gloss شفاف: هايلايت بيضاوي ناعم فوق + لمعة خفيفة على الرمز.
الوضوح على ٦٤ بكسل هو الحاكم: أي لمعة تاكل التباين بتتخفّض.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 512
SS = 3
N = S * SS
AR_FONT = "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf"
EN_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
WHITE = (255, 255, 255, 255)


# ------------------------------------------------------------------ أدوات ----

def _grad_diag(size, light, dark):
    """تدرّج قطري: أعلى شمال فاتح → أسفل يمين غامق."""
    small = 192
    g = Image.new('RGB', (small, small))
    px = g.load()
    for y in range(small):
        for x in range(small):
            t = (x + y) / (2 * (small - 1))
            px[x, y] = tuple(int(light[i] + (dark[i] - light[i]) * t) for i in range(3))
    return g.resize((size, size), Image.BICUBIC).convert('RGBA')


def rounded_mask(size, radius_frac=0.23):
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1],
                                           radius=int(size * radius_frac), fill=255)
    return mask


def tile(light, dark):
    """حلة مدورة 3D: تدرّج + هايلايت علوي + ريم لايت + ظل خارجي."""
    mask = rounded_mask(N)
    base = _grad_diag(N, light, dark)

    # هايلايت علوي واسع (إضاءة من فوق)
    hi = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(hi).ellipse([-N * 0.30, -N * 0.95, N * 1.30, N * 0.42],
                               fill=(255, 255, 255, 34))
    hi = hi.filter(ImageFilter.GaussianBlur(N * 0.03))
    base = Image.alpha_composite(base, _clip(hi, mask))

    # ريم لايت رفيع على الحرف العلوي الشمال
    rim = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(rim)
    d.rounded_rectangle([N * 0.012, N * 0.012, N * 0.988, N * 0.988],
                        radius=int(N * 0.225), outline=(255, 255, 255, 150),
                        width=int(N * 0.012))
    rim = rim.filter(ImageFilter.GaussianBlur(N * 0.004))
    base = Image.alpha_composite(base, _clip(rim, mask))

    # ظل خارجي خفيف تحت
    shadow = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [N * 0.05, N * 0.10, N * 0.95, N * 0.97],
        radius=int(N * 0.22), fill=(20, 30, 60, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(N * 0.035))
    out = Image.alpha_composite(shadow, base)
    out.putalpha(Image.composite(out.split()[3], out.split()[3], Image.new('L', (N, N), 255)))
    return out


def _clip(img, mask):
    """يقص صورة على شكل الحلة."""
    a = img.split()[3]
    img = img.copy()
    img.putalpha(Image.composite(a, Image.new('L', (N, N), 0), mask))
    return img


def glyph_canvas():
    return Image.new('RGBA', (N, N), (0, 0, 0, 0))


def text_glyph(txt, font_path, size, fill=WHITE):
    img = glyph_canvas()
    f = ImageFont.truetype(font_path, int(size * SS))
    d = ImageDraw.Draw(img)
    box = d.textbbox((0, 0), txt, font=f)
    d.text(((N - (box[2] - box[0])) / 2 - box[0], (N - (box[3] - box[1])) / 2 - box[1]),
           txt, font=f, fill=fill)
    return img


def bevel(glyph, depth=0.014):
    """يخلّي الرمز بارز: لمعة أعلى شمال + ظل أسفل يمين، جوه حدود الرمز."""
    a = glyph.split()[3]
    dx = max(2, int(N * depth))

    light = Image.new('RGBA', (N, N), (255, 255, 255, 190))
    light.putalpha(a)
    light = light.transform((N, N), Image.AFFINE, (1, 0, dx, 0, 1, dx))
    light.putalpha(Image.composite(light.split()[3], Image.new('L', (N, N), 0), a))
    light = light.filter(ImageFilter.GaussianBlur(dx * 0.5))

    shade = Image.new('RGBA', (N, N), (0, 0, 0, 120))
    shade.putalpha(a)
    shade = shade.transform((N, N), Image.AFFINE, (1, 0, -dx, 0, 1, -dx))
    shade.putalpha(Image.composite(shade.split()[3], Image.new('L', (N, N), 0), a))
    shade = shade.filter(ImageFilter.GaussianBlur(dx * 0.5))

    out = Image.alpha_composite(glyph, shade)
    return Image.alpha_composite(out, light)


def place(base, glyph, scale=1.0, dy=0.0, raised=True):
    bbox = glyph.split()[3].getbbox()
    if not bbox:
        return base
    g = glyph.crop(bbox)
    w, h = g.size
    target = N * scale
    s = min(target / w, target / h)
    g = g.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    if raised:
        pad = int(N * 0.03)
        canvas = Image.new('RGBA', (g.width + pad * 2, g.height + pad * 2), (0, 0, 0, 0))
        canvas.alpha_composite(g, (pad, pad))
        g = canvas
    x = (N - g.width) // 2
    y = (N - g.height) // 2 + int(dy * N)
    base.alpha_composite(g, (x, y))
    return base


def shape(draw_fn, color=WHITE):
    img = glyph_canvas()
    draw_fn(ImageDraw.Draw(img), color)
    return img


def gloss(tile_img):
    """غلاف شفاف لامع فوق الأيقونة: هايلايت بيضاوي ناعم في أعلى الأيقونة بس،
    عشان التباين والوضوح على ٦٤ بكسل ما يتأثرش."""
    mask = rounded_mask(N)
    gl = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(gl)
    d.ellipse([N * 0.06, -N * 0.46, N * 0.94, N * 0.26], fill=(255, 255, 255, 38))
    gl = gl.filter(ImageFilter.GaussianBlur(N * 0.035))
    out = Image.alpha_composite(tile_img, _clip(gl, mask))
    # خط لامع رفيع تحت الهايلايت (حد الغلاف)
    line = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(line).arc([N * 0.08, -N * 0.30, N * 0.92, N * 0.44],
                             25, 155, fill=(255, 255, 255, 96), width=int(N * 0.007))
    line = line.filter(ImageFilter.GaussianBlur(N * 0.006))
    out = Image.alpha_composite(out, _clip(line, mask))
    # تعميق خفيف تحت (ي رجّع التباين بعد الهايلايت)
    dark = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(dark).ellipse([-N * 0.3, N * 0.62, N * 1.3, N * 1.5], fill=(0, 0, 0, 40))
    dark = dark.filter(ImageFilter.GaussianBlur(N * 0.05))
    return Image.alpha_composite(out, _clip(dark, mask))


def save(img, path):
    img.resize((S, S), Image.LANCZOS).save(path)


# --------------------------------------------------------------- الرموز ------

def _open_book(d, c, box=(0.12, 0.3, 0.88, 0.72), lw=26):
    x0, y0, x1, y1 = [v * N for v in box]
    mid = (x0 + x1) / 2
    lw = int(lw * SS)
    d.line([(x0, y0 + (y1 - y0) * 0.12), (mid, y0), (x1, y0 + (y1 - y0) * 0.12)],
           fill=c, width=lw, joint='curve')
    d.line([(x0, y0 + (y1 - y0) * 0.12), (x0, y1), (mid, y1 - (y1 - y0) * 0.08)],
           fill=c, width=lw, joint='curve')
    d.line([(x1, y0 + (y1 - y0) * 0.12), (x1, y1), (mid, y1 - (y1 - y0) * 0.08)],
           fill=c, width=lw, joint='curve')
    d.line([(mid, y0), (mid, y1 - (y1 - y0) * 0.08)], fill=c, width=lw)


def _crescent(d, c, cx=0.5, cy=0.5, r=0.3):
    cx, cy, r = cx * N, cy * N, r * N
    big = Image.new('L', (N, N), 0)
    ImageDraw.Draw(big).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    small = Image.new('L', (N, N), 0)
    rr = r * 0.86
    ImageDraw.Draw(small).ellipse([cx - rr + r * 0.34, cy - rr, cx + rr + r * 0.34, cy + rr], fill=255)
    ring = Image.composite(big, Image.new('L', (N, N), 0), Image.eval(small, lambda v: 255 - v))
    d.bitmap((0, 0), ring, fill=c)


def icon_arabic_letters(light, dark):
    t = tile(light, dark)
    return gloss(place(t, bevel(text_glyph('أ ب', AR_FONT, 230)), 0.66))


def icon_religion_mushaf(light, dark):
    def book(d, c):
        lw = int(26 * SS)
        x0, y0, x1, y1 = 0.20 * N, 0.30 * N, 0.80 * N, 0.82 * N
        d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.03), outline=c, width=lw)
        d.line([(x0 + (x1 - x0) * 0.16, y0), (x0 + (x1 - x0) * 0.16, y1)], fill=c, width=lw)
        bx = x0 + (x1 - x0) * 0.60
        d.polygon([(bx, y0), (bx + N * 0.09, y0), (bx + N * 0.09, y0 + N * 0.16),
                   (bx + N * 0.045, y0 + N * 0.11), (bx, y0 + N * 0.16)], fill=c)
    t = tile(light, dark)
    t = place(t, bevel(shape(book)), 0.74, dy=0.055)
    return gloss(place(t, bevel(shape(lambda d, c: _crescent(d, c, 0.5, 0.26, 0.12))), 0.28))


def icon_math(light, dark):
    t = tile(light, dark)
    return gloss(place(t, bevel(text_glyph('+ −', EN_FONT, 250)), 0.62))


def icon_english(light, dark):
    t = tile(light, dark)
    return gloss(place(t, bevel(text_glyph('ABC', EN_FONT, 190)), 0.70))


def icon_science(light, dark):
    def flask(d, c):
        lw = int(26 * SS)
        neck_w = N * 0.16
        top_y, body_y = 0.22 * N, 0.46 * N
        left, right = 0.22 * N, 0.78 * N
        d.line([(N * 0.5 - neck_w / 2, top_y), (N * 0.5 - neck_w / 2, body_y)], fill=c, width=lw)
        d.line([(N * 0.5 + neck_w / 2, top_y), (N * 0.5 + neck_w / 2, body_y)], fill=c, width=lw)
        d.line([(N * 0.5 - neck_w / 2, top_y), (N * 0.5 + neck_w / 2, top_y)], fill=c, width=lw)
        d.polygon([(N * 0.5 - neck_w / 2, body_y), (left, 0.80 * N),
                   (right, 0.80 * N), (N * 0.5 + neck_w / 2, body_y)], outline=c, width=lw)
        d.line([(left, 0.80 * N), (right, 0.80 * N)], fill=c, width=lw)
        for (x, y, r) in ((0.42, 0.66, 0.030), (0.56, 0.71, 0.022), (0.50, 0.60, 0.016)):
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(flask)), 0.74))


def icon_social(light, dark):
    def globe(d, c):
        cx, cy, r = 0.5 * N, 0.5 * N, 0.30 * N
        lw = int(24 * SS)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=c, width=lw)
        d.ellipse([cx - r * 0.45, cy - r, cx + r * 0.45, cy + r], outline=c, width=int(16 * SS))
        d.line([(cx - r, cy), (cx + r, cy)], fill=c, width=int(16 * SS))
        d.arc([cx - r, cy - r * 0.62, cx + r, cy + r * 0.62], 0, 360, fill=c, width=int(16 * SS))
        d.ellipse([cx - r * 0.62, cy - r * 0.5, cx - r * 0.1, cy + r * 0.02], fill=c)
        d.ellipse([cx + r * 0.05, cy + r * 0.1, cx + r * 0.55, cy + r * 0.55], fill=c)
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(globe)), 0.76))


def icon_ict(light, dark):
    def laptop(d, c):
        lw = int(26 * SS)
        x0, y0, x1, y1 = 0.20 * N, 0.24 * N, 0.80 * N, 0.62 * N
        d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.02), outline=c, width=lw)
        d.line([(x0 - N * 0.06, y1 + N * 0.14), (x1 + N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        d.line([(x0, y1), (x0 - N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        d.line([(x1, y1), (x1 + N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        d.line([(0.44 * N, 0.34 * N), (0.44 * N, 0.48 * N)], fill=c, width=int(18 * SS))
        d.line([(0.44 * N, 0.48 * N), (0.52 * N, 0.44 * N)], fill=c, width=int(18 * SS))
        d.line([(0.44 * N, 0.48 * N), (0.50 * N, 0.52 * N)], fill=c, width=int(18 * SS))
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(laptop)), 0.78))


def icon_art(light, dark):
    def palette(d, c):
        lw = int(26 * SS)
        d.ellipse([0.16 * N, 0.18 * N, 0.84 * N, 0.82 * N], outline=c, width=lw)
        for (x, y) in ((0.34, 0.34), (0.53, 0.28), (0.68, 0.44), (0.36, 0.55), (0.60, 0.62)):
            r = 0.050
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        d.ellipse([0.60 * N, 0.50 * N, 0.74 * N, 0.64 * N], fill=(0, 0, 0, 0))
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(palette)), 0.78))


def icon_ladder(light, dark):
    def stairs(d, c):
        import math
        pts = [(0.20, 0.80), (0.20, 0.66), (0.38, 0.66), (0.38, 0.52),
               (0.56, 0.52), (0.56, 0.38), (0.74, 0.38), (0.74, 0.80)]
        d.polygon([(N * x, N * y) for x, y in pts], fill=c)
        cx, cy, r = 0.58 * N, 0.19 * N, 0.105 * N
        star = []
        for i in range(10):
            a = math.radians(-90 + i * 36)
            rr = r if i % 2 == 0 else r * 0.45
            star.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        d.polygon(star, fill=c)
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(stairs)), 0.78))


def icon_session(light, dark):
    def people(d, c):
        for (x, y, r) in ((0.50, 0.33, 0.095), (0.26, 0.40, 0.080), (0.74, 0.40, 0.080)):
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        for (x, y, w) in ((0.50, 0.47, 0.145), (0.26, 0.53, 0.115), (0.74, 0.53, 0.115)):
            d.pieslice([N * (x - w), N * y, N * (x + w), N * (y + w * 1.5)], 180, 360, fill=c)
    t = tile(light, dark)
    return gloss(place(t, bevel(shape(people)), 0.80))


# --------------------------------------------------------------- التشغيل ----

# ألوان مبهجة: أفتح وأكثر تشبّعًا من v4 (شيل الترابي والرمادي المزرق والغامق)
COLORS = {
    'arabic': ((64, 226, 212), (0, 148, 180)),
    'islamic': ((104, 226, 138), (16, 160, 92)),
    'math': ((112, 176, 255), (40, 100, 236)),
    'english': ((104, 212, 255), (16, 138, 214)),
    'science': ((255, 200, 88), (238, 128, 18)),
    'social': ((255, 168, 104), (222, 100, 42)),
    'ict': ((158, 190, 246), (84, 116, 214)),
    'art': ((255, 144, 180), (226, 68, 124)),
    'ladder': ((255, 218, 96), (238, 156, 14)),
    'session': ((128, 236, 172), (28, 172, 112)),
}

VARIANTS = [
    ('arabic_a', 'arabic', icon_arabic_letters, 'عربي: أ ب'),
    ('islamic_b', 'islamic', icon_religion_mushaf, 'دين: مصحف مقفول'),
    ('math', 'math', icon_math, 'رياضيات'),
    ('english', 'english', icon_english, 'إنجليزي'),
    ('science', 'science', icon_science, 'علوم'),
    ('social_studies', 'social', icon_social, 'دراسات'),
    ('ict', 'ict', icon_ict, 'كمبيوتر'),
    ('art', 'art', icon_art, 'رسم'),
    ('ladder', 'ladder', icon_ladder, 'السلم'),
    ('session', 'session', icon_session, 'سيشن'),
]


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    for name, color, fn, label in VARIANTS:
        light, dark = COLORS[color]
        img = fn(light, dark)
        path = os.path.join(outdir, f'{name}.png')
        save(img, path)
        print('wrote', path)


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '/downloads/icons_v5')
