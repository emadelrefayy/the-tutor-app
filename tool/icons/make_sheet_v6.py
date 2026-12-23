#!/usr/bin/env python3
"""شيت قبل/بعد لأيقونات v6 (بعد إصلاح الفضي) + نسخة ٦٤ بكسل."""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

AR = "/downloads/exam_night/assets/fonts/Tajawal-Bold.ttf"
AR_R = "/downloads/exam_night/assets/fonts/Tajawal-Regular.ttf"
NAMES = [
    ('arabic_a', 'عربي (أ ب)'),
    ('islamic_b', 'دين (مصحف مقفول)'),
    ('math', 'رياضيات'),
    ('english', 'إنجليزي'),
    ('science', 'علوم'),
    ('social_studies', 'دراسات'),
    ('ict', 'كمبيوتر'),
    ('art', 'رسم'),
    ('ladder', 'السلم'),
    ('session', 'سيشن'),
]

BIG = 160
SMALL = 64
PAD = 24
ROW_H = BIG + 46
COL = 200
SCOL = 100
LABEL = 300


def main(v5dir, v6dir, out):
    W = PAD + COL * 2 + SCOL + LABEL + PAD
    H = 118 + len(NAMES) * ROW_H + PAD
    sheet = Image.new('RGB', (W, H), (250, 250, 252))
    d = ImageDraw.Draw(sheet)
    f_title = ImageFont.truetype(AR, 26)
    f_head = ImageFont.truetype(AR, 28)
    f_name = ImageFont.truetype(AR, 30)
    f_small = ImageFont.truetype(AR_R, 20)

    d.text((W / 2, 44), 'أيقونات المواد — قبل / بعد (v6: رمز أبيض نضيف)', font=f_title,
           fill=(25, 30, 45), anchor='mm')
    x_before = PAD + COL / 2
    x_after = PAD + COL + COL / 2
    x_small = PAD + COL * 2 + SCOL / 2
    d.text((x_before, 100), 'قبل (v4)', font=f_head, fill=(90, 95, 110), anchor='mm')
    d.text((x_after, 100), 'بعد (v6)', font=f_head, fill=(90, 95, 110), anchor='mm')
    d.text((x_small, 100), '٦٤ بكسل', font=f_head, fill=(90, 95, 110), anchor='mm')

    y = 118
    for name, label in NAMES:
        d.line([(PAD, y), (W - PAD, y)], fill=(228, 231, 238), width=2)
        d.text((W - PAD - 8, y + ROW_H / 2 - 4), label, font=f_name,
               fill=(25, 30, 45), anchor='rm')
        for x, path in ((x_before, os.path.join(v5dir, name + '.png')),
                        (x_after, os.path.join(v6dir, name + '.png'))):
            if not os.path.exists(path):
                continue
            im = Image.open(path).convert('RGBA').resize((BIG, BIG), Image.LANCZOS)
            sheet.paste(im, (int(x - BIG / 2), int(y + 16)), im)
        p5 = os.path.join(v6dir, name + '.png')
        if os.path.exists(p5):
            sm = Image.open(p5).convert('RGBA').resize((SMALL, SMALL), Image.LANCZOS)
            sheet.paste(sm, (int(x_small - SMALL / 2), int(y + 16 + (BIG - SMALL) / 2)), sm)
        y += ROW_H
    sheet.save(out)
    print('wrote', out, sheet.size)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3])
