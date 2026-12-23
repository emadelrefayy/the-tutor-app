#!/usr/bin/env python3
"""نسخة ٤ من أيقونات المواد — بعد رفض عماد لطقم v3.

    python3 tool/icons/make_icons_v4.py /downloads/icons_v4

الفكرة: رمز واحد أبيض واضح في نص حلة مدورة، من غير تدرجات جوّه الرمز ولا
ظل تقيل. كل رمز متجرّب على ٦٤ بكسل (حجم الكارت الصغير) قبل ما يتعتمد.

المعيار اللي بنحكم بيه (طلب الأب ٢٣/١٢): الطفل يعرف المادة من الرمز في أقل
من ثانية على ٦٤ بكسل. أي رمز مش مفهوم = بيتبدّل.

الرموز المتعارف عليها (شوف tool/icons/README_icons.md للمصادر):
- العربي: حروف عربية «أ ب» (زي ما الإنجليزي بيستخدم ABC) — مش حرف واحد غريب.
- الدين: كتاب مفتوح + هلال، أو سجادة صلاة، أو مسبحة — مش مئذنة (المئذنة
  اتقرأت «إيد مرفوعة» عند عماد).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 512
SS = 4          # supersampling
N = S * SS
AR_FONT = "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf"
EN_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
WHITE = (255, 255, 255, 255)


# ------------------------------------------------------------------ أدوات ----

def _grad(size, top, bottom):
    g = Image.new('RGBA', (1, size))
    for y in range(size):
        t = y / max(1, size - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    return g.resize((size, size))


def tile(top, bottom):
    """حلة مدورة: تدرّج خفيف من فوق لتحت + حواف مدورة."""
    img = _grad(N, top, bottom).convert('RGBA')
    mask = Image.new('L', (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, N - 1, N - 1], radius=int(N * 0.23), fill=255)
    img.putalpha(mask)
    # لمعة خفيفة فوق (مش ظل جوّه الرمز)
    hi = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(hi).ellipse([-N * 0.35, -N * 0.75, N * 1.35, N * 0.30], fill=(255, 255, 255, 26))
    hi.putalpha(Image.composite(hi.split()[3], Image.new('L', (N, N), 0), mask))
    return Image.alpha_composite(img, hi)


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


def place(base, glyph, scale=1.0, dy=0.0):
    """يحط الرمز في نص الحلة، بحجم نسبي من عرض الحلة."""
    bbox = glyph.split()[3].getbbox()
    if not bbox:
        return base
    g = glyph.crop(bbox)
    w, h = g.size
    target = N * scale
    s = min(target / w, target / h)
    g = g.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    x = (N - g.width) // 2
    y = (N - g.height) // 2 + int(dy * N)
    base.alpha_composite(g, (x, y))
    return base


def shape(draw_fn, color=WHITE):
    img = glyph_canvas()
    draw_fn(ImageDraw.Draw(img), color)
    return img


def save(img, path):
    img.resize((S, S), Image.LANCZOS).save(path)


# --------------------------------------------------------------- الرموز ------

def icon_arabic_letters(top, bot):
    """«أ ب» — الحروف نفسها هي الرمز المتعارف عليه لمادة العربي."""
    t = tile(top, bot)
    g = text_glyph('أ ب', AR_FONT, 230)
    return place(t, g, 0.66)


def icon_arabic_alif(top, bot):
    """«أ» كبيرة لوحدها — أبسط رمز ممكن، زي A للإنجليزي."""
    t = tile(top, bot)
    return place(t, text_glyph('أ', AR_FONT, 300), 0.52)


def icon_arabic_book(top, bot):
    """كتاب مفتوح وجوّاه «أ ب» — الكتاب بيفرّقه عن الدين (اللي فيه هلال)."""
    t = tile(top, bot)
    book = shape(lambda d, c: _open_book(d, c, box=(0.12, 0.30, 0.88, 0.80), lw=22))
    t = place(t, book, 0.80)
    letters = text_glyph('أ ب', AR_FONT, 170)
    return place(t, letters, 0.44, dy=-0.02)


def _open_book(d, c, box=(0.12, 0.3, 0.88, 0.72), lw=26):
    x0, y0, x1, y1 = [v * N for v in box]
    mid = (x0 + x1) / 2
    lw = int(lw * SS)
    # صفحتين بخطوط منحنية
    d.line([(x0, y0 + (y1 - y0) * 0.12), (mid, y0), (x1, y0 + (y1 - y0) * 0.12)], fill=c, width=lw, joint='curve')
    d.line([(x0, y0 + (y1 - y0) * 0.12), (x0, y1), (mid, y1 - (y1 - y0) * 0.08)], fill=c, width=lw, joint='curve')
    d.line([(x1, y0 + (y1 - y0) * 0.12), (x1, y1), (mid, y1 - (y1 - y0) * 0.08)], fill=c, width=lw, joint='curve')
    d.line([(mid, y0), (mid, y1 - (y1 - y0) * 0.08)], fill=c, width=lw)


def _crescent(d, c, cx=0.5, cy=0.5, r=0.3):
    """هلال: دايرة كبيرة ناقص دايرة متزحزحة."""
    cx, cy, r = cx * N, cy * N, r * N
    big = Image.new('L', (N, N), 0)
    ImageDraw.Draw(big).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    small = Image.new('L', (N, N), 0)
    rr = r * 0.86
    ImageDraw.Draw(small).ellipse([cx - rr + r * 0.34, cy - rr, cx + rr + r * 0.34, cy + rr], fill=255)
    ring = Image.composite(big, Image.new('L', (N, N), 0), Image.eval(small, lambda v: 255 - v))
    d.bitmap((0, 0), ring, fill=c)


def icon_religion_book(top, bot):
    """كتاب مفتوح + هلال فوقه = التربية الدينية."""
    t = tile(top, bot)
    t = place(t, shape(lambda d, c: _open_book(d, c, box=(0.14, 0.46, 0.86, 0.84), lw=22)), 0.76)
    return place(t, shape(lambda d, c: _crescent(d, c, 0.5, 0.26, 0.13)), 0.30)


def icon_religion_rug(top, bot):
    """سجادة صلاة بمحراب — رمز الصلاة من غير مئذنة ولا إيد مرفوعة."""
    def rug(d, c):
        x0, y0, x1, y1 = 0.18 * N, 0.24 * N, 0.82 * N, 0.80 * N
        lw = int(24 * SS)
        d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.03), outline=c, width=lw)
        # محراب: قوس في النص
        ax0, ax1 = x0 + (x1 - x0) * 0.22, x1 - (x1 - x0) * 0.22
        ay1 = y1 - (y1 - y0) * 0.12
        ay0 = y0 + (y1 - y0) * 0.30
        d.arc([ax0, ay0, ax1, ay0 + (ax1 - ax0)], 180, 360, fill=c, width=lw)
        d.line([(ax0, ay0 + (ax1 - ax0) / 2), (ax0, ay1)], fill=c, width=lw)
        d.line([(ax1, ay0 + (ax1 - ax0) / 2), (ax1, ay1)], fill=c, width=lw)
        d.line([(ax0, ay1), (ax1, ay1)], fill=c, width=lw)
    t = tile(top, bot)
    return place(t, shape(rug), 0.72)


def icon_religion_beads(top, bot):
    """مسبحة: خرزات في نص دايرة + شرّابة."""
    def beads(d, c):
        cx, cy, r = 0.5 * N, 0.46 * N, 0.27 * N
        n = 11
        import math
        for i in range(n):
            a = math.radians(-90 + i * (360 / n))
            x, y = cx + r * math.cos(a), cy + r * math.sin(a)
            rr = N * 0.035
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=c)
        # الشرّابة تحت
        d.line([(cx, cy + r), (cx, cy + r + N * 0.10)], fill=c, width=int(26 * SS))
        d.ellipse([cx - N * 0.045, cy + r + N * 0.10 - N * 0.03,
                   cx + N * 0.045, cy + r + N * 0.10 + N * 0.06], fill=c)
    t = tile(top, bot)
    return place(t, shape(beads), 0.80)


def icon_math(top, bot):
    """الموجب والسالب — قرار عماد نفسه، بيفضل زي ما هو."""
    t = tile(top, bot)
    return place(t, text_glyph('+ −', EN_FONT, 250), 0.62)


def icon_english(top, bot):
    """ABC — الرمز المتعارف عليه للغة."""
    t = tile(top, bot)
    return place(t, text_glyph('ABC', EN_FONT, 190), 0.70)


def icon_science(top, bot):
    """دورق بعُنق طويل وفقاعات — رمز العلوم."""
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
    t = tile(top, bot)
    return place(t, shape(flask), 0.74)


def icon_social(top, bot):
    """كرة أرضية: دايرة + خطوط طول وعرض + يابسة مبسّطة."""
    def globe(d, c):
        cx, cy, r = 0.5 * N, 0.5 * N, 0.30 * N
        lw = int(24 * SS)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=c, width=lw)
        d.ellipse([cx - r * 0.45, cy - r, cx + r * 0.45, cy + r], outline=c, width=int(16 * SS))
        d.line([(cx - r, cy), (cx + r, cy)], fill=c, width=int(16 * SS))
        d.arc([cx - r, cy - r * 0.62, cx + r, cy + r * 0.62], 0, 360, fill=c, width=int(16 * SS))
        # يابسة
        d.ellipse([cx - r * 0.62, cy - r * 0.5, cx - r * 0.1, cy + r * 0.02], fill=c)
        d.ellipse([cx + r * 0.05, cy + r * 0.1, cx + r * 0.55, cy + r * 0.55], fill=c)
    t = tile(top, bot)
    return place(t, shape(globe), 0.76)


def icon_ict(top, bot):
    """شاشة + كيبورد — الكمبيوتر."""
    def laptop(d, c):
        lw = int(26 * SS)
        x0, y0, x1, y1 = 0.20 * N, 0.24 * N, 0.80 * N, 0.62 * N
        d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.02), outline=c, width=lw)
        d.line([(x0 - N * 0.06, y1 + N * 0.14), (x1 + N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        d.line([(x0, y1), (x0 - N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        d.line([(x1, y1), (x1 + N * 0.06, y1 + N * 0.14)], fill=c, width=lw)
        # مؤشر جوّه الشاشة
        d.line([(0.44 * N, 0.34 * N), (0.44 * N, 0.48 * N)], fill=c, width=int(18 * SS))
        d.line([(0.44 * N, 0.48 * N), (0.52 * N, 0.44 * N)], fill=c, width=int(18 * SS))
        d.line([(0.44 * N, 0.48 * N), (0.50 * N, 0.52 * N)], fill=c, width=int(18 * SS))
    t = tile(top, bot)
    return place(t, shape(laptop), 0.78)


def icon_art(top, bot):
    """بالِت + فرشاة."""
    def palette(d, c):
        lw = int(24 * SS)
        d.ellipse([0.14 * N, 0.20 * N, 0.80 * N, 0.80 * N], outline=c, width=lw)
        for (x, y) in ((0.30, 0.36), (0.48, 0.30), (0.62, 0.42), (0.33, 0.56)):
            r = 0.045
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        d.line([(0.62 * N, 0.66 * N), (0.86 * N, 0.86 * N)], fill=c, width=int(30 * SS))
    t = tile(top, bot)
    return place(t, shape(palette), 0.76)


def icon_ladder(top, bot):
    """سلم/درجات + نجمة — الترقّي في اللعبة."""
    def stairs(d, c):
        pts = [(0.20, 0.78), (0.20, 0.62), (0.40, 0.62), (0.40, 0.46),
               (0.60, 0.46), (0.60, 0.30), (0.78, 0.30), (0.78, 0.78)]
        d.line(pts, fill=c, width=int(30 * SS), joint='curve')
        d.line([(0.20 * N, 0.78 * N), (0.78 * N, 0.78 * N)], fill=c, width=int(30 * SS))
        # نجمة صغيرة فوق
        import math
        cx, cy, r = 0.60 * N, 0.17 * N, 0.10 * N
        star = []
        for i in range(10):
            a = math.radians(-90 + i * 36)
            rr = r if i % 2 == 0 else r * 0.45
            star.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        d.polygon(star, fill=c)
    t = tile(top, bot)
    return place(t, shape(stairs), 0.76)


def icon_session(top, bot):
    """٣ أشخاص — السيشن الجماعي."""
    def people(d, c):
        for (x, y, r) in ((0.50, 0.34, 0.10), (0.28, 0.40, 0.085), (0.72, 0.40, 0.085)):
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        for (x, y, w, h) in ((0.50, 0.60, 0.20, 0.13), (0.28, 0.64, 0.15, 0.10), (0.72, 0.64, 0.15, 0.10)):
            d.rounded_rectangle([N * (x - w), N * (y - h), N * (x + w), N * (y + h)],
                                radius=int(N * 0.05), fill=c)
    t = tile(top, bot)
    return place(t, shape(people), 0.80)



# ------------------------------------------------- تحسينات بعد المعاينة ----
# (نسخ محسّنة من الرموز اللي ما كانتش واضحة على ٦٤ بكسل)


def icon_religion_book(top, bot):
    """هلال فوق كتاب مفتوح — الرمزين منفصلين عشان ما يتلخبطوش."""
    t = tile(top, bot)
    t = place(t, shape(lambda d, c: _open_book(d, c, box=(0.13, 0.50, 0.87, 0.84), lw=22)), 0.78)
    return place(t, shape(lambda d, c: _crescent(d, c, 0.5, 0.27, 0.14)), 0.34)


def icon_religion_mushaf(top, bot):
    """مصحف مقفول: كتاب بحزام وعلامة + هلال على الغلاف."""
    def book(d, c):
        lw = int(26 * SS)
        x0, y0, x1, y1 = 0.20 * N, 0.30 * N, 0.80 * N, 0.82 * N
        d.rounded_rectangle([x0, y0, x1, y1], radius=int(N * 0.03), outline=c, width=lw)
        d.line([(x0 + (x1 - x0) * 0.16, y0), (x0 + (x1 - x0) * 0.16, y1)], fill=c, width=lw)
        # علامة الكتاب
        bx = x0 + (x1 - x0) * 0.60
        d.polygon([(bx, y0), (bx + N * 0.09, y0), (bx + N * 0.09, y0 + N * 0.16),
                   (bx + N * 0.045, y0 + N * 0.11), (bx, y0 + N * 0.16)], fill=c)
    t = tile(top, bot)
    t = place(t, shape(book), 0.76, dy=0.06)
    return place(t, shape(lambda d, c: _crescent(d, c, 0.5, 0.26, 0.12)), 0.28)


def icon_religion_beads(top, bot):
    """مسبحة بخيط واضح — الخرزات مربوطة بخط عشان تتقرا مسبحة مش نقط."""
    def beads(d, c):
        import math
        cx, cy, r = 0.5 * N, 0.47 * N, 0.26 * N
        n = 9
        pts = [(cx + r * math.cos(math.radians(-90 + i * (360 / n))),
                cy + r * math.sin(math.radians(-90 + i * (360 / n)))) for i in range(n)]
        d.line(pts + [pts[0]], fill=c, width=int(18 * SS), joint='curve')
        for (x, y) in pts:
            rr = N * 0.045
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=c)
        d.line([(cx, cy + r), (cx, cy + r + N * 0.09)], fill=c, width=int(20 * SS))
        d.ellipse([cx - N * 0.05, cy + r + N * 0.10, cx + N * 0.05, cy + r + N * 0.21], fill=c)
    t = tile(top, bot)
    return place(t, shape(beads), 0.82)


def icon_art(top, bot):
    """بالِت الرسم — بالِت ونقط ألوان بس، من غير فرشاة (الفرشاة اتقرأت مكبّر)."""
    def palette(d, c):
        lw = int(26 * SS)
        d.ellipse([0.16 * N, 0.18 * N, 0.84 * N, 0.82 * N], outline=c, width=lw)
        for (x, y) in ((0.34, 0.34), (0.53, 0.28), (0.68, 0.44), (0.36, 0.55), (0.60, 0.62)):
            r = 0.050
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        # فتحة الإبهام
        d.ellipse([0.60 * N, 0.50 * N, 0.74 * N, 0.64 * N], fill=(0, 0, 0, 0))
    t = tile(top, bot)
    return place(t, shape(palette), 0.78)


def icon_ladder(top, bot):
    """درجات سلم مصمتة + نجمة — مصمتة عشان تبان على ٦٤ بكسل."""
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
    t = tile(top, bot)
    return place(t, shape(stairs), 0.78)


def icon_session(top, bot):
    """٣ أشخاص منفصلين — رأس + كتفين لكل واحد، بينهم فراغ."""
    def people(d, c):
        for (x, y, r) in ((0.50, 0.33, 0.095), (0.26, 0.40, 0.080), (0.74, 0.40, 0.080)):
            d.ellipse([N * x - N * r, N * y - N * r, N * x + N * r, N * y + N * r], fill=c)
        for (x, y, w) in ((0.50, 0.47, 0.145), (0.26, 0.53, 0.115), (0.74, 0.53, 0.115)):
            d.pieslice([N * (x - w), N * y, N * (x + w), N * (y + w * 1.5)], 180, 360, fill=c)
    t = tile(top, bot)
    return place(t, shape(people), 0.80)


# --------------------------------------------------------------- التشغيل ----

COLORS = {
    'arabic': ((14, 148, 148), (10, 122, 122)),
    'islamic': ((38, 166, 91), (24, 132, 72)),
    'math': ((58, 118, 232), (36, 88, 190)),
    'english': ((18, 150, 214), (12, 116, 176)),
    'science': ((224, 140, 40), (190, 108, 22)),
    'social': ((186, 128, 76), (152, 100, 56)),
    'ict': ((78, 96, 128), (54, 68, 96)),
    'art': ((232, 92, 116), (200, 64, 92)),
    'ladder': ((224, 168, 32), (190, 138, 18)),
    'session': ((48, 170, 112), (30, 138, 88)),
}

VARIANTS = [
    ('arabic_a', 'arabic', icon_arabic_letters, 'أ ب'),
    ('arabic_b', 'arabic', icon_arabic_alif, 'أ لوحدها'),
    ('arabic_c', 'arabic', icon_arabic_book, 'كتاب + أ ب'),
    ('islamic_a', 'islamic', icon_religion_book, 'كتاب + هلال'),
    ('islamic_b', 'islamic', icon_religion_mushaf, 'مصحف مقفول'),
    ('islamic_c', 'islamic', icon_religion_beads, 'مسبحة'),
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
    made = []
    for name, color, fn, label in VARIANTS:
        top, bot = COLORS[color]
        img = fn(top, bot)
        path = os.path.join(outdir, f'{name}.png')
        save(img, path)
        made.append((name, label, path))
        print('wrote', path)
    return made


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else '/downloads/icons_v4')
