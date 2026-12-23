#!/usr/bin/env python3
"""نسخة ٣ من أيقونات المواد: الرمز + الاسم بالعربي والإنجليزي على الأيقونة.

نفس رسم make_icons.py بالظبط، بس الرمز بيتقص ويكبر لفوق، وتحتيه سطرين:
العربي كبير والإنجليزي أصغر. وبيطلّع كمان نسخة «بدون نص» الرمز فيها أكبر،
عشان الكارت الصغير (64px) اللي النص مش بيتقرا فيه.

    python3 tool/icons/make_icons_v3.py /downloads/icons_v3
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_icons as M  # noqa: E402

S = 512
SS = M.SS
AR_FONT = "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf"
EN_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

LABELS = {
    "subject_arabic": ("عربي", "Arabic"),
    "subject_islamic": ("دين", "Religion"),
    "subject_math": ("رياضيات", "Math"),
    "subject_english": ("إنجليزي", "English"),
    "subject_science": ("علوم", "Science"),
    "subject_social": ("دراسات", "Social Studies"),
    "subject_ict": ("كمبيوتر", "ICT"),
    "subject_art": ("رسم", "Art"),
    "ladder": ("السلم", "Ladder"),
    "session": ("سيشن", "Session"),
}

def icon_math_flat():
    """الموجب والسالب عريانين: الرمزين في نص الأيقونة من غير أي حد أو ظل حواليهم."""
    c = M.tile((47, 123, 224), (22, 74, 160))
    return M.raised_text(c, "+−", WHITE, None, size=175, flat=True)


WHITE = (255, 255, 255, 255)
INK = (26, 32, 44, 235)


def ar(size):
    return ImageFont.truetype(AR_FONT, size)


def en(size):
    return ImageFont.truetype(EN_FONT, size)


def fit(img, box_w, box_h):
    bbox = img.split()[3].getbbox()
    crop = img.crop(bbox)
    cw, ch = crop.size
    s = min(box_w / cw, box_h / ch)
    return crop.resize((max(1, int(cw * s)), max(1, int(ch * s))), Image.LANCZOS)


def parts(fn):
    """(القاعدة النضيفة، الرمز لوحده)."""
    M.NO_TILE = False
    fn()
    tile_img = M.LAST_TILE
    M.NO_TILE = True
    try:
        sym = fn()
    finally:
        M.NO_TILE = False
    return tile_img, sym


def compose(fn, mode, sym_w=0.88, sym_h=0.56, sym_top=6):
    tile_img, sym = parts(fn)
    w = tile_img.size[0]
    inner = (S - 2 * 26) * SS
    canvas = tile_img.copy()
    piece = fit(sym, inner * sym_w, inner * sym_h)
    key = [k for k, val in M.ICONS.items() if val is fn][0]
    y_off = (26 + sym_top) * SS
    if mode == "plain":
        # نسخة «رمز بس» المعتمدة (قرار عماد ٢٣/١٢): مفيش نص، فالرمز بيتوسّط
        # في الأيقونة بالظبط — أفقي ورأسي.
        y_off = (canvas.size[0] - piece.size[1]) // 2
    canvas.alpha_composite(piece, ((w - piece.size[0]) // 2, y_off))

    if mode != "plain":
        ar_text, en_text = LABELS[key]
        d = ImageDraw.Draw(canvas)
    if mode == "ar":
        size = 170 * SS
        while size > 30 * SS:
            f = ar(size)
            if d.textlength(ar_text, font=f, direction="rtl", language="ar") <= inner * 0.92:
                break
            size -= 2 * SS
        d.text((w // 2, 415 * SS), ar_text, font=ar(size), fill=WHITE, anchor="mm",
               direction="rtl", language="ar", stroke_width=int(6 * SS), stroke_fill=INK)
    if mode == "labeled":
        # العربي: أكبر مقاس يدخل في العرض
        # هامش آمن: أطول كلمة (رياضيات) لازم تفضل بعيدة عن حافة الأيقونة،
        # ومسار الحد الغامق بيتحسب معاها.
        size = 84 * SS
        while size > 24 * SS:
            f = ar(size)
            if d.textlength(ar_text, font=f, direction="rtl", language="ar") <= inner * 0.70:
                break
            size -= 2 * SS
        d.text((w // 2, 372 * SS), ar_text, font=ar(size), fill=WHITE, anchor="mm",
               direction="rtl", language="ar", stroke_width=int(4.5 * SS), stroke_fill=INK)
        # الإنجليزي أصغر، ونفس الحد الغامق عشان يبان على أي لون
        size = 44 * SS
        while size > 18 * SS:
            f = en(size)
            if d.textlength(en_text, font=f) <= inner * 0.78:
                break
            size -= 2 * SS
        d.text((w // 2, 448 * SS), en_text, font=en(size), fill=(255, 255, 255, 240),
               anchor="mm", stroke_width=int(3 * SS), stroke_fill=INK)
    return canvas


def card(icon_path, title_ar, title_en, y, canvas, icon_x_right):
    """كارت مادة زي اللي في اللعبة: أيقونة 64 + الاسم + عدد الأسئلة + زرار العب."""
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle((20, y, 760, y + 118), radius=18, fill=(255, 255, 255),
                        outline=(222, 230, 240), width=2)
    icon = Image.open(icon_path).convert("RGBA").resize((64, 64), Image.LANCZOS)
    canvas.alpha_composite(icon, (icon_x_right - 64, y + 27))
    name = title_ar
    d.text((icon_x_right - 78, y + 34), name, font=ar(30), fill=(22, 28, 40),
           anchor="rm", direction="rtl", language="ar")
    d.text((icon_x_right - 78, y + 76), "24 سؤال", font=ar(21), fill=(120, 132, 148),
           anchor="rm", direction="rtl", language="ar")
    d.rounded_rectangle((44, y + 38, 154, y + 80), radius=21, fill=(21, 101, 192))
    d.text((99, y + 59), "العب", font=ar(22), fill=(255, 255, 255), anchor="mm",
           direction="rtl", language="ar")


def mock(name, paths, ar_text, en_text):
    W, H = 780, 820
    c = Image.new("RGBA", (W, H), (238, 243, 249, 255))
    d = ImageDraw.Draw(c)
    d.text((W - 24, 18), ar_text, font=ar(34), fill=(22, 28, 40), anchor="ra",
           direction="rtl", language="ar")
    d.text((W - 24, 58), en_text, font=en(22), fill=(110, 122, 138), anchor="ra")
    rows = [
        ("١) الأيقونة وعليها العربي والإنجليزي", paths["labeled"]),
        ("٢) الأيقونة بالعربي بس، بخط كبير", paths["ar"]),
        ("٣) أيقونة بدون نص + الاسم في الكارت", paths["plain"]),
    ]
    y = 104
    for cap, path in rows:
        d.text((W - 24, y), cap, font=ar(19), fill=(70, 80, 95), anchor="ra",
               direction="rtl", language="ar")
        card(path, ar_text, en_text, y + 26, c, 730)
        y += 152
    x = 82
    for cap, path in ((("بالعربي والإنجليزي"), paths["labeled"]),
                      ("بالعربي بس", paths["ar"]),
                      ("بدون نص", paths["plain"])):
        d.text((x + 96, y + 4), cap + " — 64px ×3", font=ar(17), fill=(70, 80, 95),
               anchor="ma", direction="rtl", language="ar")
        small = Image.open(path).convert("RGBA").resize((64, 64), Image.LANCZOS)
        c.alpha_composite(small.resize((192, 192), Image.NEAREST), (x, y + 34))
        x += 212
    return c.convert("RGB")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/downloads/icons_v3"
    os.makedirs(os.path.join(out, "plain"), exist_ok=True)
    os.makedirs(os.path.join(out, "cards"), exist_ok=True)
    # الرياضيات: الموجب والسالب عريانين بدل الرمز البارز بالحد الغامق.
    M.ICONS["subject_math"] = icon_math_flat
    for key, fn in M.ICONS.items():
        ar_text, en_text = LABELS[key]
        lab = compose(fn, "labeled").resize((S, S), Image.LANCZOS)
        ar_only = compose(fn, "ar", sym_h=0.48, sym_top=8).resize((S, S), Image.LANCZOS)
        plain = compose(fn, "plain", sym_w=0.94, sym_h=0.86, sym_top=14).resize((S, S), Image.LANCZOS)
        paths = {"labeled": os.path.join(out, f"{key}.png"),
                 "ar": os.path.join(out, "ar", f"{key}.png"),
                 "plain": os.path.join(out, "plain", f"{key}.png")}
        os.makedirs(os.path.join(out, "ar"), exist_ok=True)
        for k, pth in paths.items():
            {"labeled": lab, "ar": ar_only, "plain": plain}[k].save(pth)
        mock(key, paths, ar_text, en_text).save(os.path.join(out, "cards", f"{key}_card.png"))
        print(key, "ok")


if __name__ == "__main__":
    main()
