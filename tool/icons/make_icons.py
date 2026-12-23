#!/usr/bin/env python3
"""مولّد أيقونات 3D للعبة ذا تيوتور — المواد + السلم + السيشن.

الرسم كله هنا بكود، عشان الأيقونات تتعدّل وتتكرر بنفس الشكل:
قاعدة مربعة بحواف مدوّرة + تدرّج لوني + لمعة من فوق + ظل ناعم + الرمز بارز
بحدود فاتحة وظل تحته. النتيجة PNG بمقاس 512 مع خلفية شفافة.

    python3 tool/icons/make_icons.py /downloads/icons
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZE = 512
SS = 4  # supersampling للرسم الناعم

# لو NO_TILE، القاعدة بترجع شفافة عشان نطلع الرمز لوحده.
NO_TILE = False
LAST_TILE = None


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def vertical_gradient(size, top, bottom):
    img = Image.new("RGB", (1, size), top)
    d = ImageDraw.Draw(img)
    for y in range(size):
        d.point((0, y), fill=lerp(top, bottom, y / max(1, size - 1)))
    return img.resize((size, size), Image.BILINEAR)


def rounded_mask(size, radius):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=radius, fill=255
    )
    return mask


def tile(top, bottom, pad=26, corner=0.22):
    """القاعدة: مربع مدوّر بتدرّج، لمعة من فوق، وظل ناعم تحته."""
    global LAST_TILE
    w = SIZE * SS
    if NO_TILE:
        return Image.new("RGBA", (w, w), (0, 0, 0, 0))
    canvas = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    inner = w - pad * 2
    r = int(inner * corner)
    mask = rounded_mask(inner, r)

    # ظل ناعم تحت القاعدة
    sh_mask = Image.new("L", (w, w), 0)
    sh_mask.paste(mask, (pad, pad + int(10 * SS)))
    sh_mask = sh_mask.filter(ImageFilter.GaussianBlur(int(11 * SS)))
    shadow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 105), (0, 0), sh_mask)
    canvas = Image.alpha_composite(canvas, shadow)

    grad = vertical_gradient(inner, top, bottom).convert("RGBA")
    body = Image.new("RGBA", (inner, inner), (0, 0, 0, 0))
    body.paste(grad, (0, 0), mask)

    # لمعة زجاج من فوق
    gloss = Image.new("RGBA", (inner, inner), (0, 0, 0, 0))
    ImageDraw.Draw(gloss).ellipse(
        (-inner * 0.25, -inner * 0.72, inner * 1.25, inner * 0.42),
        fill=(255, 255, 255, 44),
    )
    gloss = gloss.filter(ImageFilter.GaussianBlur(int(inner * 0.05)))
    body = Image.alpha_composite(
        body, Image.composite(gloss, Image.new("RGBA", (inner, inner), (0, 0, 0, 0)), mask))

    # حد فاتح رفيع حوالين القاعدة
    edge = Image.new("RGBA", (inner, inner), (0, 0, 0, 0))
    ImageDraw.Draw(edge).rounded_rectangle(
        (2, 2, inner - 3, inner - 3), radius=r,
        outline=(255, 255, 255, 70), width=max(2, inner // 150),
    )
    body = Image.alpha_composite(
        body, Image.composite(edge, Image.new("RGBA", (inner, inner), (0, 0, 0, 0)), mask))

    canvas.paste(body, (pad, pad), body)
    LAST_TILE = canvas
    return canvas


def font(size):
    for path in (
        "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf",
        "/downloads/exam_night/assets/fonts/ReadexPro-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def raised_text(canvas, text, fill, outline, y_shift=0, size=250, flat=False):
    """الرمز نفسه بارز: ظل غامق تحته + حد فاتح + اللون في النص.

    flat=True بيرسم الرمز عريان: من غير ظل ومن غير حد حواليه.
    """
    w = canvas.size[0]
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    f = font(int(size * SS))
    box = d.textbbox((0, 0), text, font=f)
    x = (w - (box[2] - box[0])) / 2 - box[0]
    y = (w - (box[3] - box[1])) / 2 - box[1] + y_shift * SS

    if flat:
        # عريان: النص لوحده على الخلفية، مفيش حد ولا ظل حواليه.
        d.text((x, y), text, font=f, fill=fill)
        return Image.alpha_composite(canvas, layer)

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((x, y + 10 * SS), text, font=f, fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(6 * SS))
    canvas = Image.alpha_composite(canvas, shadow)

    d.text((x, y), text, font=f, fill=fill, stroke_width=int(7 * SS), stroke_fill=outline)
    return Image.alpha_composite(canvas, layer)


def shape(canvas, draw_fn, top=(255, 255, 255), bottom=(214, 228, 240)):
    """رمز مرسوم بارز: ظل ناعم تحته، وتعبئة بتدرّج من فوق لتحت، ولمعة خفيفة."""
    w = canvas.size[0]
    raw = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(raw))
    mask = raw.split()[3]

    # ظل
    sh = Image.new("L", (w, w), 0)
    sh.paste(mask, (0, int(9 * SS)))
    sh = sh.filter(ImageFilter.GaussianBlur(int(7 * SS)))
    shadow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 85), (0, 0), sh)
    canvas = Image.alpha_composite(canvas, shadow)

    # تعبئة متدرّجة
    grad = vertical_gradient(w, top, bottom).convert("RGBA")
    body = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    body.paste(grad, (0, 0), mask)

    # لمعة في النص العلوي من الشكل
    gloss = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(gloss).ellipse(
        (-w * 0.1, -w * 0.55, w * 1.1, w * 0.45), fill=(255, 255, 255, 90))
    gloss = gloss.filter(ImageFilter.GaussianBlur(int(10 * SS)))
    body = Image.alpha_composite(
        body, Image.composite(gloss, Image.new("RGBA", (w, w), (0, 0, 0, 0)), mask))

    return Image.alpha_composite(canvas, body)


def finish(canvas, path):
    out = canvas.resize((SIZE, SIZE), Image.LANCZOS)
    out.save(path)
    return path


# ------------------------------------------------------------------ المواد ----

def icon_arabic():
    c = tile((22, 168, 168), (10, 110, 118))
    return raised_text(c, "ض", (255, 255, 255, 255), (8, 74, 80, 255), size=250)


def icon_islamic():
    c = tile((31, 169, 91), (16, 112, 62))

    def mosque(d):
        w = c.size[0]
        cx = w // 2
        # القاعدة
        d.rounded_rectangle((cx - 180 * SS, 336 * SS, cx + 180 * SS, 424 * SS),
                            radius=16 * SS, fill=(255, 255, 255, 255))
        # جسم الجامع والقبة
        d.rectangle((cx - 120 * SS, 330 * SS, cx + 120 * SS, 402 * SS),
                    fill=(255, 255, 255, 255))
        d.pieslice((cx - 120 * SS, 184 * SS, cx + 120 * SS, 408 * SS),
                   180, 360, fill=(255, 255, 255, 255))
        # رقبة القبة والهلال
        d.rectangle((cx - 34 * SS, 152 * SS, cx + 34 * SS, 178 * SS),
                    fill=(255, 255, 255, 255))
        d.ellipse((cx - 40 * SS, 88 * SS, cx + 40 * SS, 168 * SS),
                  fill=(255, 255, 255, 255))
        d.ellipse((cx - 24 * SS, 76 * SS, cx + 54 * SS, 156 * SS),
                  fill=(0, 0, 0, 0))
        # مآذن
        for sx in (-1, 1):
            x = cx + sx * 158 * SS
            d.rounded_rectangle((x - 24 * SS, 236 * SS, x + 24 * SS, 424 * SS),
                                radius=14 * SS, fill=(255, 255, 255, 255))
            d.pieslice((x - 32 * SS, 196 * SS, x + 32 * SS, 268 * SS),
                       180, 360, fill=(255, 255, 255, 255))

    c = shape(c, mosque)
    # باب مقوّس بلون القاعدة الغامق (بعد التعبئة عشان يبان)
    d = ImageDraw.Draw(c)
    cx = c.size[0] // 2
    d.pieslice((cx - 62 * SS, 296 * SS, cx + 62 * SS, 420 * SS),
               180, 360, fill=(16, 112, 62, 255))
    d.rectangle((cx - 62 * SS, 358 * SS, cx + 62 * SS, 424 * SS),
                fill=(16, 112, 62, 255))
    return c


def icon_math():
    c = tile((47, 123, 224), (22, 74, 160))
    return raised_text(c, "+−", (255, 255, 255, 255), (18, 56, 124, 255), size=175)


def icon_english():
    c = tile((23, 169, 224), (10, 108, 168))

    def bubble(d):
        d.rounded_rectangle((90 * SS, 150 * SS, 422 * SS, 340 * SS),
                            radius=46 * SS, fill=(255, 255, 255, 255))
        d.polygon([(150 * SS, 336 * SS), (150 * SS, 420 * SS), (232 * SS, 340 * SS)],
                  fill=(255, 255, 255, 255))

    c = shape(c, bubble)
    return raised_text(c, "A", (10, 108, 168, 255), (255, 255, 255, 0), y_shift=-6, size=175)


def icon_science():
    c = tile((245, 158, 11), (196, 112, 10))
    cx = c.size[0] // 2

    def body(d):
        d.rounded_rectangle((cx - 42 * SS, 116 * SS, cx + 42 * SS, 250 * SS),
                            radius=10 * SS, fill=(255, 255, 255, 255))
        d.polygon([(cx - 48 * SS, 238 * SS), (cx + 48 * SS, 238 * SS),
                   (cx + 152 * SS, 396 * SS), (cx - 152 * SS, 396 * SS)],
                  fill=(255, 255, 255, 255))
        d.ellipse((cx - 152 * SS, 344 * SS, cx + 152 * SS, 444 * SS),
                  fill=(255, 255, 255, 255))

    c = shape(c, body)

    # قناع الدورق نفسه (عشان السائل ما يطلعش بره)
    inside = Image.new("L", c.size, 0)
    idr = ImageDraw.Draw(inside)
    idr.polygon([(cx - 48 * SS, 238 * SS), (cx + 48 * SS, 238 * SS),
                 (cx + 152 * SS, 396 * SS), (cx - 152 * SS, 396 * SS)], fill=255)
    idr.ellipse((cx - 152 * SS, 344 * SS, cx + 152 * SS, 444 * SS), fill=255)

    liq = Image.new("RGBA", c.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(liq)
    ld.ellipse((cx - 124 * SS, 292 * SS, cx + 124 * SS, 372 * SS),
               fill=(178, 96, 6, 255))
    ld.rectangle((cx - 124 * SS, 332 * SS, cx + 124 * SS, 392 * SS),
                 fill=(178, 96, 6, 255))
    ld.ellipse((cx - 124 * SS, 356 * SS, cx + 124 * SS, 428 * SS),
               fill=(214, 124, 14, 255))
    c = Image.alpha_composite(
        c, Image.composite(liq, Image.new("RGBA", c.size, (0, 0, 0, 0)), inside))

    d = ImageDraw.Draw(c)
    for bx, by, br in ((-58, 340, 17), (14, 356, 13), (62, 322, 10)):
        d.ellipse((cx + (bx - br) * SS, (by - br) * SS,
                   cx + (bx + br) * SS, (by + br) * SS), fill=(255, 255, 255, 235))
    return c


def icon_social():
    c = tile((226, 152, 92), (176, 102, 50))

    def globe(d):
        d.ellipse((118 * SS, 118 * SS, 394 * SS, 394 * SS), fill=(255, 255, 255, 255))

    c = shape(c, globe)
    d = ImageDraw.Draw(c)
    ink = (150, 84, 38, 255)
    d.ellipse((118 * SS, 118 * SS, 394 * SS, 394 * SS), outline=ink, width=6 * SS)
    d.ellipse((196 * SS, 118 * SS, 316 * SS, 394 * SS), outline=ink, width=6 * SS)
    d.line((118 * SS, 256 * SS, 394 * SS, 256 * SS), fill=ink, width=6 * SS)
    d.arc((118 * SS, 170 * SS, 394 * SS, 342 * SS), 0, 180, fill=ink, width=5 * SS)
    d.arc((118 * SS, 170 * SS, 394 * SS, 342 * SS), 180, 360, fill=ink, width=5 * SS)
    return c


def icon_ict():
    c = tile((75, 107, 138), (47, 70, 92))

    def laptop(d):
        d.rounded_rectangle((128 * SS, 150 * SS, 384 * SS, 330 * SS),
                            radius=22 * SS, fill=(255, 255, 255, 255))
        d.rounded_rectangle((96 * SS, 330 * SS, 416 * SS, 384 * SS),
                            radius=18 * SS, fill=(255, 255, 255, 255))

    c = shape(c, laptop)
    d = ImageDraw.Draw(c)
    d.rounded_rectangle((156 * SS, 178 * SS, 356 * SS, 302 * SS),
                        radius=12 * SS, fill=(47, 70, 92, 255))
    for i, y in enumerate((206, 240, 274)):
        d.rounded_rectangle((180 * SS, y * SS, (300 - i * 40) * SS, (y + 14) * SS),
                            radius=7 * SS, fill=(126, 214, 255, 255))
    return c


def icon_art():
    c = tile((239, 90, 90), (185, 58, 58))

    def palette(d):
        d.ellipse((96 * SS, 118 * SS, 386 * SS, 388 * SS), fill=(255, 255, 255, 255))
        d.ellipse((222 * SS, 232 * SS, 286 * SS, 296 * SS), fill=(185, 58, 58, 255))

    c = shape(c, palette)
    d = ImageDraw.Draw(c)
    for (cx, cy, col) in ((170, 196, (245, 158, 11)), (246, 172, (47, 123, 224)),
                          (326, 200, (31, 169, 91)), (176, 296, (23, 169, 224))):
        d.ellipse(((cx - 26) * SS, (cy - 26) * SS, (cx + 26) * SS, (cy + 26) * SS),
                  fill=col + (255,))

    # فرشاة رسم: يد خشب + حلقة معدنية + شعرية مدبّبة على الباليتة
    d.line((452 * SS, 474 * SS, 378 * SS, 400 * SS), fill=(216, 160, 88, 255), width=34 * SS)
    d.ellipse((424 * SS, 446 * SS, 482 * SS, 504 * SS), fill=(216, 160, 88, 255))
    d.line((378 * SS, 400 * SS, 344 * SS, 366 * SS), fill=(206, 214, 226, 255), width=42 * SS)
    d.polygon([(359 * SS, 351 * SS), (282 * SS, 288 * SS), (268 * SS, 302 * SS),
               (329 * SS, 381 * SS)], fill=(56, 56, 70, 255))
    return c


# ------------------------------------------------------------------- اللعب ----

def icon_ladder():
    c = tile((231, 178, 63), (169, 122, 18))

    def steps(d):
        ink = (255, 255, 255, 255)
        # كل درجة نازلة لتحت لحد أرضية السلم، فالسلم بيطلع متّصل مش درجات مقطوعة
        for x, y in ((92, 322), (180, 264), (268, 206), (356, 148)):
            d.rounded_rectangle((x * SS, y * SS, (x + 116) * SS, 392 * SS),
                                radius=16 * SS, fill=ink)

    c = shape(c, steps)
    d = ImageDraw.Draw(c)
    # نجمة على أعلى درجة
    cx, cy, r = 414, 100, 44
    pts = []
    for k in range(10):
        ang = -math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.45
        pts.append(((cx + rr * math.cos(ang)) * SS, (cy + rr * math.sin(ang)) * SS))
    d.polygon(pts, fill=(255, 255, 255, 255))
    return c


def icon_session():
    c = tile((46, 184, 114), (27, 127, 76))

    def people(d):
        white = (255, 255, 255, 255)
        for cx in (170, 342):
            d.ellipse(((cx - 44) * SS, 150 * SS, (cx + 44) * SS, 238 * SS), fill=white)
            d.pieslice(((cx - 74) * SS, 226 * SS, (cx + 74) * SS, 400 * SS),
                       180, 360, fill=white)
        d.ellipse((212 * SS, 190 * SS, 300 * SS, 278 * SS), fill=(27, 127, 76, 255))
        d.pieslice((176 * SS, 268 * SS, 336 * SS, 430 * SS), 180, 360,
                   fill=(27, 127, 76, 255))

    return shape(c, people)


ICONS = {
    "subject_arabic": icon_arabic,
    "subject_islamic": icon_islamic,
    "subject_math": icon_math,
    "subject_english": icon_english,
    "subject_science": icon_science,
    "subject_social": icon_social,
    "subject_ict": icon_ict,
    "subject_art": icon_art,
    "ladder": icon_ladder,
    "session": icon_session,
}


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "/downloads/icons"
    os.makedirs(out_dir, exist_ok=True)
    for name, fn in ICONS.items():
        path = finish(fn(), os.path.join(out_dir, f"{name}.png"))
        print(path)


if __name__ == "__main__":
    main()
