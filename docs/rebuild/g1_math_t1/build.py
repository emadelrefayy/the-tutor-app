#!/usr/bin/env python3
"""بناء بنك أسئلة مؤلَّف بمنهجية الثابت/المتغيّر — رياضيات أولى ابتدائي ترم أول.

بيقرا: structure.json (تقسيم المنهج) + constants.json (الثوابت) + coverage.json (التغطية)
وبيطلّع: bank.json (الأسئلة) + audit.jsonl (سجل تدقيق لكل سؤال) + coverage-report.md

مفيش أي نص أو صورة من الكتاب. الأرقام والسياق بيتولّدوا بكود ببذرة ثابتة.
"""
import json
import os
import random

BASE = os.path.dirname(os.path.abspath(__file__))
OUT = BASE
AR = "٠١٢٣٤٥٦٧٨٩"


def ar(n):
    return "".join(AR[int(c)] if c.isdigit() else c for c in str(n))


def num(n, lang):
    return ar(n) if lang == "ar" else str(n)


# ---------- الثوابت: حقائق وقواعد منطقها واحد ----------
CONSTANTS = {
    "C-COUNT-01": {"rule": "عدد العناصر = عدد الأشياء المرسومة", "form": "count(S)=|S|"},
    "C-ADD-01": {"rule": "مجموع عددين صحيحين موجبين", "form": "a + b = c"},
    "C-SUB-01": {"rule": "الفرق بين عددين صحيحين موجبين", "form": "a - b = c"},
    "C-CMP-01": {"rule": "مقارنة عددين: الأكبر هو البعيد عن الصفر يمينًا", "form": "a > b iff a - b > 0"},
    "C-PLACE-01": {"rule": "عدد الآحاد = باقي القسمة على ١٠", "form": "ones(n) = n mod 10"},
    "C-PLACE-02": {"rule": "عدد العشرات = حاصل القسمة الصحيحة على ١٠", "form": "tens(n) = n // 10"},
    "C-TIME-01": {"rule": "الساعة بعد ساعة = (h + 1) mod 12", "form": "h' = (h + 1) mod 12"},
    "C-LEN-01": {"rule": "الأطول = الأكبر في القياس", "form": "longer = argmax(len)"},
    "C-BOND-01": {"rule": "الجزء الناقص = الكل − الجزء المعطى", "form": "missing = total - given"},
}

# ---------- التقسيم (من فهرس المنهج) + المفاهيم القابلة للاختبار ----------
STRUCTURE = {
    "grade": 1, "term": 1, "subject": "math",
    "units": [
        {"unit": "الفصل الأول", "title": "الأعداد حتى ١٠",
         "concepts": ["عدّ حتى ١٠", "مكوّنات العدد حتى ١٠"]},
        {"unit": "الفصل الثاني", "title": "ما هو الموقع؟",
         "concepts": ["الترتيب والموقع (أول/أخير، قبل/بعد)"]},
        {"unit": "الفصل الثالث", "title": "الجمع",
         "concepts": ["جمع حتى ١٠", "الجمع بإضافة عدد"]},
        {"unit": "الفصل الرابع", "title": "الطرح",
         "concepts": ["طرح حتى ١٠"]},
        {"unit": "الفصل الخامس", "title": "مقارنة الأطوال",
         "concepts": ["مقارنة الأطوال"]},
        {"unit": "الفصل السادس", "title": "تمثيل البيانات",
         "concepts": ["قراءة عدد من تمثيل بسيط"]},
        {"unit": "الفصل السابع", "title": "الأعداد الأكبر من ١٠",
         "concepts": ["عدّ حتى ٢٠", "مقارنة أعداد حتى ٢٠", "عدد الآحاد والعشرات"]},
        {"unit": "الفصل الثامن", "title": "قراءة الساعة",
         "concepts": ["الساعة الكاملة", "الوقت بعد ساعة"]},
        {"unit": "الفصل التاسع", "title": "العمليات التي تتضمن ٢ أعداد",
         "concepts": ["مسألة كلامية بخطوة واحدة"]},
    ],
}

# ---------- خريطة التغطية: مفهوم → عدد الأسئلة المطلوب لكل مستوى ----------
COVERAGE = {}
for u in STRUCTURE["units"]:
    for c in u["concepts"]:
        COVERAGE[c] = {"easy": 2, "medium": 2, "hard": 1}

# ---------- متغيّرات: سياقات عربية وإنجليزية ----------
CTX = {
    "ar": [
        {"name": "تفاح", "unit": "تفاحة", "plural": "تفاحات", "verb": "في السلة"},
        {"name": "كرة", "unit": "كرة", "plural": "كرات", "verb": "في الصندوق"},
        {"name": "قلم", "unit": "قلم", "plural": "أقلام", "verb": "على المكتب"},
        {"name": "بالون", "unit": "بالون", "plural": "بالونات", "verb": "في الحفلة"},
        {"name": "كتاب", "unit": "كتاب", "plural": "كتب", "verb": "في المكتبة"},
        {"name": "زهرة", "unit": "زهرة", "plural": "زهرات", "verb": "في الحديقة"},
    ],
    "en": [
        {"name": "apple", "plural": "apples"},
        {"name": "ball", "plural": "balls"},
        {"name": "pencil", "plural": "pencils"},
        {"name": "balloon", "plural": "balloons"},
        {"name": "book", "plural": "books"},
        {"name": "flower", "plural": "flowers"},
    ],
}

PEOPLE_AR = ["ليلى", "يوسف", "مريم", "كريم", "سلمى", "عمر", "نور", "سامي"]
PEOPLE_EN = ["Layla", "Yousef", "Mariam", "Karim", "Salma", "Omar", "Nour", "Sami"]


def shapes_svg(count, color="#2563EB", size=86, kind="circle"):
    cols = 5 if count > 4 else count
    rows = (count + cols - 1) // cols
    w, h = cols * (size + 18), rows * (size + 18)
    parts = [f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}">']
    for i in range(count):
        r, c = divmod(i, cols)
        x, y = c * (size + 18) + 10, r * (size + 18) + 10
        if kind == "star":
            import math
            pts = []
            for k in range(10):
                rad = size / 2 if k % 2 == 0 else size / 5
                ang = -math.pi / 2 + k * math.pi / 5
                pts.append(f"{x+size/2+rad*math.cos(ang):.1f},{y+size/2+rad*math.sin(ang):.1f}")
            parts.append(f'<polygon points="{" ".join(pts)}" fill="{color}"/>')
        else:
            parts.append(f'<circle cx="{x+size/2}" cy="{y+size/2}" r="{size/2}" fill="{color}"/>')
    parts.append("</svg>")
    return "".join(parts)


def clock_svg(hour, size=280, arabic_digits=True):
    """ساعة مرسومة — الطفل يقراها من الصورة، والعقربين جوه حلقة الأرقام."""
    import math
    c = size / 2
    r_out = c - 4
    parts = [f'<svg width="{size}" height="{size}" viewBox="0 0 {size} {size}">',
             f'<circle cx="{c}" cy="{c}" r="{r_out}" fill="#fff" stroke="#1E293B" stroke-width="5"/>']
    for k in range(1, 13):
        ang = math.radians(k * 30 - 90)
        x1, y1 = c + (r_out - 9) * math.cos(ang), c + (r_out - 9) * math.sin(ang)
        x2, y2 = c + (r_out - 19) * math.cos(ang), c + (r_out - 19) * math.sin(ang)
        parts.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="#94A3B8" stroke-width="3"/>')
        tx, ty = c + (r_out - 36) * math.cos(ang), c + (r_out - 36) * math.sin(ang)
        parts.append(f'<text x="{tx:.1f}" y="{ty:.1f}" text-anchor="middle" dominant-baseline="central" '
                     f'font-size="21" font-weight="700" fill="#0F172A" font-family="DejaVu Sans">{(ar(k) if arabic_digits else str(k))}</text>')
    parts.append(f'<line x1="{c}" y1="{c}" x2="{c}" y2="{c - (r_out - 72)}" stroke="#475569" stroke-width="5" stroke-linecap="round"/>')
    ah = math.radians(hour * 30 - 90)
    parts.append(f'<line x1="{c}" y1="{c}" x2="{c + (r_out-92)*math.cos(ah):.1f}" y2="{c + (r_out-92)*math.sin(ah):.1f}" '
                 f'stroke="#0F172A" stroke-width="13" stroke-linecap="round"/>')
    parts.append(f'<circle cx="{c}" cy="{c}" r="8" fill="#0F172A"/>')
    parts.append("</svg>")
    return "".join(parts)


def numberline_svg(start, jump, lo=0, hi=10, w=660, h=150, arabic_labels=True):
    """خط أعداد مرسوم: نقطة البداية + قفزة واحدة لكل عدد مضاف. الرسم هو شرح المفهوم."""
    pad = 50
    step = (w - 2 * pad) / (hi - lo)
    y = h - 45
    p = [f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
         f'<line x1="{pad}" y1="{y}" x2="{w-pad}" y2="{y}" stroke="#334155" stroke-width="4"/>']
    for v in range(lo, hi + 1):
        x = pad + (v - lo) * step
        p.append(f'<line x1="{x:.1f}" y1="{y-8}" x2="{x:.1f}" y2="{y+8}" stroke="#334155" stroke-width="3"/>')
        p.append(f'<text x="{x:.1f}" y="{y+32}" text-anchor="middle" font-size="19" font-weight="700" '
                 f'fill="#0F172A" font-family="DejaVu Sans">{(ar(v) if arabic_labels else str(v))}</text>')
    x0 = pad + (start - lo) * step
    p.append(f'<circle cx="{x0:.1f}" cy="{y}" r="9" fill="#2563EB"/>')
    for j in range(jump):
        xa = pad + (start + j - lo) * step
        xb = pad + (start + j + 1 - lo) * step
        my = y - 34 - j * 12
        p.append(f'<path d="M {xa:.1f} {y-12} Q {(xa+xb)/2:.1f} {my:.1f} {xb:.1f} {y-12}" fill="none" '
                 f'stroke="#EF4444" stroke-width="3"/>')
        p.append(f'<polygon points="{xb:.1f},{y-12} {xb-5:.1f},{y-21} {xb+5:.1f},{y-21}" fill="#EF4444"/>')
    p.append("</svg>")
    return "".join(p)


def build():
    rnd = random.Random(1010)
    bank, audit = [], []

    def emit(*, lang, concept, unit, difficulty, stem, options, answer, rule,
             constant, values, visual="", seed=None):
        qid = f"A-G1-M-T1-{len(bank)+1:03d}"
        # ترتيب الاختيارات يتغيّر بشكل ثابت لكل سؤال — عشان الإجابة متبقاش دايمًا في نفس المكان
        k = int(qid[-3:]) % len(options)
        options = list(options[k:]) + list(options[:k])
        rec = {"id": qid, "grade": 1, "term": 1, "subject": "math", "lang": lang,
               "unit": unit, "concept": concept, "difficulty": difficulty,
               "stem": stem, "options": options, "answer": answer,
               "visual": visual, "origin": "authored"}
        bank.append(rec)
        audit.append({"id": qid, "constant_ids": [constant], "variable_seed": seed if seed is not None else 1010,
                      "generated_values": values, "answer_rule": rule, "answer": answer,
                      "concept": concept, "difficulty": difficulty})

    # ١) عدّ حتى ١٠
    for lang in ("ar", "en"):
        for diff, n in (("easy", 4), ("medium", 7), ("hard", 10)):
            if lang == "ar":
                stem = f"كم كرة زرقاء في الصورة؟"
            else:
                stem = "How many blue balls are there?"
            opts = [num(n - 1, lang), num(n, lang), num(n + 1, lang)]
            emit(lang=lang, concept="عدّ حتى ١٠", unit="الفصل الأول", difficulty=diff,
                 stem=stem, options=opts, answer=num(n, lang),
                 rule=f"count(S) = {n}", constant="C-COUNT-01",
                 values={"count": n}, visual=shapes_svg(n))
            break  # سؤال واحد لكل مستوى، واللغة التانية بنفس الأرقام لكن صياغتها

    # ٢) مكوّنات العدد حتى ١٠
    for diff, (total, given) in (("easy", (5, 2)), ("medium", (8, 3)), ("hard", (10, 6))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"مع {PEOPLE_AR[0]} {num(given, 'ar')} {CTX['ar'][2]['plural']}، وتحتاج {num(total, 'ar')} {CTX['ar'][2]['plural']}. كم {CTX['ar'][2]['unit']} تحتاج؟"
            else:
                stem = f"{PEOPLE_EN[0]} has {given} {CTX['en'][2]['plural']} and needs {total}. How many more does she need?"
            miss = total - given
            opts = [num(miss, lang), num(miss + 1, lang), num(miss - 1, lang)]
            emit(lang=lang, concept="مكوّنات العدد حتى ١٠", unit="الفصل الأول", difficulty=diff,
                 stem=stem, options=opts, answer=num(miss, lang),
                 rule=f"{total} - {given} = {miss}", constant="C-BOND-01",
                 values={"total": total, "given": given})

    # ٣) الترتيب والموقع
    for diff, pos in (("easy", 1), ("medium", 3), ("hard", 5)):
        for lang in ("ar", "en"):
            n = 5
            if lang == "ar":
                stem = f"في صف من {num(n, 'ar')} أطفال، {PEOPLE_AR[1]} هو رقم {num(pos, 'ar')} من البداية. كم طفلًا أمامه؟"
            else:
                stem = f"In a line of {n} children, {PEOPLE_EN[1]} is number {pos}. How many children are before him?"
            ans = pos - 1
            opts = [num(ans, lang), num(ans + 1, lang), num(ans + 2, lang)]
            emit(lang=lang, concept="الترتيب والموقع (أول/أخير، قبل/بعد)", unit="الفصل الثاني",
                 difficulty=diff, stem=stem, options=opts, answer=num(ans, lang),
                 rule=f"{pos} - 1 = {ans}", constant="C-SUB-01", values={"position": pos})

    # ٤) جمع حتى ١٠
    for diff, (a, b) in (("easy", (3, 2)), ("medium", (5, 4)), ("hard", (7, 3))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"في المكتب {num(a, 'ar')} {CTX['ar'][4]['plural']}، وأضاف {PEOPLE_AR[2]} {num(b, 'ar')} {CTX['ar'][4]['plural']}. كم {CTX['ar'][4]['unit']} في المكتب؟"
            else:
                stem = f"There are {a} {CTX['en'][4]['plural']} on the shelf, and {PEOPLE_EN[2]} adds {b}. How many {CTX['en'][4]['plural']} are there now?"
            s = a + b
            opts = [num(s, lang), num(s + 1, lang), num(s - 1, lang)]
            emit(lang=lang, concept="جمع حتى ١٠", unit="الفصل الثالث", difficulty=diff,
                 stem=stem, options=opts, answer=num(s, lang), rule=f"{a} + {b} = {s}",
                 constant="C-ADD-01", values={"a": a, "b": b})

    # ٥) طرح حتى ١٠
    for diff, (a, b) in (("easy", (5, 1)), ("medium", (8, 3)), ("hard", (10, 4))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"مع {PEOPLE_AR[3]} {num(a, 'ar')} {CTX['ar'][0]['plural']}، وأكل {num(b, 'ar')} منها. كم {CTX['ar'][0]['unit']} بقي؟"
            else:
                stem = f"{PEOPLE_EN[3]} has {a} {CTX['en'][0]['plural']} and eats {b}. How many are left?"
            r = a - b
            opts = [num(r, lang), num(r + 1, lang), num(r + 2, lang)]
            emit(lang=lang, concept="طرح حتى ١٠", unit="الفصل الرابع", difficulty=diff,
                 stem=stem, options=opts, answer=num(r, lang), rule=f"{a} - {b} = {r}",
                 constant="C-SUB-01", values={"a": a, "b": b})

    # ٦) مقارنة الأطوال
    for diff, (l1, l2, l3) in (("easy", (4, 7, 5)), ("medium", (9, 6, 11)), ("hard", (12, 15, 14))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = (f"طول شريط أحمر {num(l1, 'ar')} سنتيمترات، وشريط أزرق {num(l2, 'ar')} سنتيمترات، "
                        f"وشريط أخضر {num(l3, 'ar')} سنتيمترات. أي الشرائط أطول؟")
                opts = ["الشريط الأحمر", "الشريط الأزرق", "الشريط الأخضر"]
                longest = max((l1, "الشريط الأحمر"), (l2, "الشريط الأزرق"), (l3, "الشريط الأخضر"))[1]
                ans = longest
            else:
                stem = (f"Red ribbon {l1} cm, blue ribbon {l2} cm, green ribbon {l3} cm. "
                        f"Which ribbon is the longest?")
                opts = ["the red ribbon", "the blue ribbon", "the green ribbon"]
                ans = max((l1, "the red ribbon"), (l2, "the blue ribbon"), (l3, "the green ribbon"))[1]
            emit(lang=lang, concept="مقارنة الأطوال", unit="الفصل الخامس", difficulty=diff,
                 stem=stem, options=opts, answer=ans,
                 rule=f"argmax({l1},{l2}) → {'red' if l1>l2 else 'blue'}", constant="C-LEN-01",
                 values={"red": l1, "blue": l2})

    # ٧) قراءة عدد من تمثيل بسيط
    for diff, counts in (("easy", [3, 1]), ("medium", [4, 2]), ("hard", [5, 3])):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = "في الجدول: كرات حمراء ٣ وكرات زرقاء ١. كم كرة حمراء أكثر من الزرقاء؟" if counts == [3, 1] else \
                       f"في الجدول: كرات حمراء {num(counts[0], 'ar')} وكرات زرقاء {num(counts[1], 'ar')}. كم كرة حمراء أكثر من الزرقاء؟"
            else:
                stem = f"The table shows {counts[0]} red balls and {counts[1]} blue balls. How many more red than blue?"
            d = counts[0] - counts[1]
            opts = [num(d, lang), num(d + 1, lang), num(d + 2, lang)]
            emit(lang=lang, concept="قراءة عدد من تمثيل بسيط", unit="الفصل السادس", difficulty=diff,
                 stem=stem, options=opts, answer=num(d, lang),
                 rule=f"{counts[0]} - {counts[1]} = {d}", constant="C-SUB-01",
                 values={"red": counts[0], "blue": counts[1]})

    # ٨) عدّ حتى ٢٠
    for diff, n in (("easy", 12), ("medium", 16), ("hard", 20)):
        for lang in ("ar", "en"):
            stem = f"كم نجمة صفراء في الصورة؟" if lang == "ar" else "How many yellow stars are there?"
            opts = [num(n, lang), num(n + 1, lang), num(n - 1, lang)]
            emit(lang=lang, concept="عدّ حتى ٢٠", unit="الفصل السابع", difficulty=diff,
                 stem=stem, options=opts, answer=num(n, lang), rule=f"count(S) = {n}",
                 constant="C-COUNT-01", values={"count": n},
                 visual=shapes_svg(n, color="#F59E0B", kind="star"))

    # ٩) مقارنة أعداد حتى ٢٠
    for diff, (a, b, cc) in (("easy", (8, 13, 11)), ("medium", (17, 12, 15)), ("hard", (19, 20, 18))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"أي الأعداد أصغر: {num(a, 'ar')} أم {num(b, 'ar')} أم {num(cc, 'ar')}؟"
                ans = min(a, b, cc)
                opts = [num(a, 'ar'), num(b, 'ar'), num(cc, 'ar')]
            else:
                stem = f"Which number is the smallest: {a}, {b} or {cc}?"
                ans = min(a, b, cc)
                opts = [num(a, lang), num(b, lang), num(cc, lang)]
            emit(lang=lang, concept="مقارنة أعداد حتى ٢٠", unit="الفصل السابع", difficulty=diff,
                 stem=stem, options=opts, answer=num(ans, lang),
                 rule=f"min({a},{b}) = {ans}", constant="C-CMP-01", values={"a": a, "b": b})

    # ١٠) عدد الآحاد والعشرات
    for diff, n in (("easy", 14), ("medium", 18), ("hard", 20)):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"ما عدد الآحاد في العدد {num(n, 'ar')}؟"
            else:
                stem = f"How many ones are there in {n}?"
            ones = n % 10
            cands = [ones, n // 10, ones + 1, ones + 2, ones + 3]
            picked = []
            for c in cands:
                if c not in picked and c >= 0:
                    picked.append(c)
                if len(picked) == 3:
                    break
            opts = [num(c, lang) for c in picked]
            emit(lang=lang, concept="عدد الآحاد والعشرات", unit="الفصل السابع", difficulty=diff,
                 stem=stem, options=opts, answer=num(ones, lang),
                 rule=f"{n} mod 10 = {ones}", constant="C-PLACE-01", values={"n": n})

    # ١١) الساعة الكاملة + الوقت بعد ساعة
    for diff, h in (("easy", 3), ("medium", 7), ("hard", 11)):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = "انظر إلى الساعة في الصورة. كم ستكون الساعة بعد ساعة واحدة؟"
            else:
                stem = "Look at the clock. What time will it be in one hour?"
            nh = h + 1
            opts = [num(nh, lang), num(nh + 1, lang), num(h, lang)]
            emit(lang=lang, concept="الوقت بعد ساعة", unit="الفصل الثامن", difficulty=diff,
                 stem=stem, options=opts, answer=num(nh, lang),
                 rule=f"({h} + 1) = {nh}", constant="C-TIME-01", values={"h": h},
                 visual=clock_svg(h))

    # ١٢) مسألة كلامية بخطوة واحدة
    for diff, (a, b) in (("easy", (6, 2)), ("medium", (9, 4)), ("hard", (13, 5))):
        for lang in ("ar", "en"):
            if lang == "ar":
                stem = f"في الحافلة {num(a, 'ar')} ركاب، نزل منهم {num(b, 'ar')} في المحطة. كم راكبًا بقي؟"
            else:
                stem = f"There are {a} children on the bus and {b} get off. How many are left?"
            r = a - b
            opts = [num(r, lang), num(r + 1, lang), num(a + b, lang)]
            emit(lang=lang, concept="مسألة كلامية بخطوة واحدة", unit="الفصل التاسع",
                 difficulty=diff, stem=stem, options=opts, answer=num(r, lang),
                 rule=f"{a} - {b} = {r}", constant="C-SUB-01", values={"a": a, "b": b})

    # ١٣) عدّ حتى ١٠ — إكمال المستويات الناقصة (عربي)
    for diff, n, color, kind, word in (
            ("easy", 2, "#2563EB", "circle", "كرة زرقاء"),
            ("medium", 6, "#F59E0B", "star", "نجمة صفراء"),
            ("medium", 8, "#16A34A", "circle", "كرة خضراء"),
            ("hard", 10, "#2563EB", "circle", "كرة زرقاء")):
        stem = f"كم {word} في الصورة؟"
        opts = [num(n - 1, "ar"), num(n, "ar"), num(n + 1, "ar")]
        emit(lang="ar", concept="عدّ حتى ١٠", unit="الفصل الأول", difficulty=diff,
             stem=stem, options=opts, answer=num(n, "ar"), rule=f"count(S) = {n}",
             constant="C-COUNT-01", values={"count": n},
             visual=shapes_svg(n, color=color, kind=kind))

    # ١٤) الجمع بإضافة عدد — نبدأ من عدد ونعدّ بعده (عربي)
    for diff, start, jump, use_line in (
            ("easy", 4, 2, True),
            ("easy", 5, 1, False),
            ("medium", 6, 3, True),
            ("medium", 7, 2, False),
            ("hard", 7, 3, True)):
        total = start + jump
        if use_line:
            stem = f"على خط الأعداد نبدأ من {num(start, 'ar')} ونقفز {num(jump, 'ar')} قفزات. على أي عدد نقف؟"
            vis = numberline_svg(start, jump)
        else:
            stem = f"بدأ العدّ من {num(start, 'ar')} وعدّ {num(jump, 'ar')} آخر. على أي عدد وقف؟"
            vis = ""
        opts = [num(total - 1, "ar"), num(total, "ar"), num(total + 1, "ar")]
        emit(lang="ar", concept="الجمع بإضافة عدد", unit="الفصل الثالث", difficulty=diff,
             stem=stem, options=opts, answer=num(total, "ar"),
             rule=f"{start} + {jump} = {total}", constant="C-ADD-01",
             values={"start": start, "jump": jump}, visual=vis)

    # ١٥) الساعة الكاملة — نقرا الساعة من الصورة (عربي)
    for diff, h, order in (
            ("easy", 3, [3, 4, 2]),
            ("easy", 8, [9, 8, 7]),
            ("medium", 6, [6, 5, 7]),
            ("medium", 10, [9, 10, 11]),
            ("hard", 11, [11, 10, 12])):
        stem = "انظر إلى الساعة في الصورة. كم الساعة؟"
        opts = [f"الساعة {num(v, 'ar')}" for v in order]
        emit(lang="ar", concept="الساعة الكاملة", unit="الفصل الثامن", difficulty=diff,
             stem=stem, options=opts, answer=f"الساعة {num(h, 'ar')}",
             rule=f"عقرب الساعة على {h} وعقرب الدقايق على ١٢ ⇒ الساعة {h}", constant="C-TIME-01",
             values={"hour": h}, visual=clock_svg(h))

    # ١٦) النسخة الإنجليزية — عدّ حتى ١٠ (إكمال)
    for diff, n, color, kind, word in (
            ("easy", 3, "#2563EB", "circle", "blue balls"),
            ("medium", 6, "#F59E0B", "star", "yellow stars"),
            ("medium", 8, "#16A34A", "circle", "green balls"),
            ("hard", 10, "#2563EB", "circle", "blue balls")):
        stem = f"How many {word} are there?"
        opts = [str(n - 1), str(n), str(n + 1)]
        emit(lang="en", concept="عدّ حتى ١٠", unit="الفصل الأول", difficulty=diff,
             stem=stem, options=opts, answer=str(n), rule=f"count(S) = {n}",
             constant="C-COUNT-01", values={"count": n},
             visual=shapes_svg(n, color=color, kind=kind))

    # ١٧) النسخة الإنجليزية — الجمع بإضافة عدد
    for diff, start, jump, use_line in (
            ("easy", 4, 2, True),
            ("easy", 5, 1, False),
            ("medium", 6, 3, True),
            ("medium", 7, 2, False),
            ("hard", 7, 3, True)):
        total = start + jump
        if use_line:
            stem = f"Start at {start} and count on {jump}. Where do you stop?"
            vis = numberline_svg(start, jump, arabic_labels=False)
        else:
            stem = f"Start at {start} and count on {jump} more. Where do you stop?"
            vis = ""
        opts = [str(total - 1), str(total), str(total + 1)]
        emit(lang="en", concept="الجمع بإضافة عدد", unit="الفصل الثالث", difficulty=diff,
             stem=stem, options=opts, answer=str(total), rule=f"{start} + {jump} = {total}",
             constant="C-ADD-01", values={"start": start, "jump": jump}, visual=vis)

    # ١٨) النسخة الإنجليزية — الساعة الكاملة
    for diff, h, order in (
            ("easy", 3, [3, 4, 2]),
            ("easy", 8, [9, 8, 7]),
            ("medium", 6, [6, 5, 7]),
            ("medium", 10, [9, 10, 11]),
            ("hard", 11, [11, 10, 12])):
        stem = "Look at the clock. What time is it?"
        opts = [f"{v} o'clock" for v in order]
        emit(lang="en", concept="الساعة الكاملة", unit="الفصل الثامن", difficulty=diff,
             stem=stem, options=opts, answer=f"{h} o'clock",
             rule=f"hour hand on {h}, minute hand on 12 => {h} o'clock", constant="C-TIME-01",
             values={"hour": h}, visual=clock_svg(h, arabic_digits=False))

    return bank, audit


def main():
    bank, audit = build()
    json.dump(CONSTANTS, open(f"{OUT}/constants.json", "w"), ensure_ascii=False, indent=1)
    json.dump(STRUCTURE, open(f"{OUT}/structure.json", "w"), ensure_ascii=False, indent=1)
    json.dump(COVERAGE, open(f"{OUT}/coverage.json", "w"), ensure_ascii=False, indent=1)
    json.dump(bank, open(f"{OUT}/bank.json", "w"), ensure_ascii=False, indent=1)
    with open(f"{OUT}/audit.jsonl", "w") as f:
        for a in audit:
            f.write(json.dumps(a, ensure_ascii=False) + "\n")

    # تقرير تغطية: مفهوم → مطلوب / مولّد لكل مستوى
    have = {}
    for q in bank:
        have.setdefault(q["concept"], {}).setdefault(q["difficulty"], 0)
        have[q["concept"]][q["difficulty"]] += 1
    per_lang = {}
    for q in bank:
        per_lang.setdefault(q["lang"], {}).setdefault(q["concept"], {}).setdefault(q["difficulty"], 0)
        per_lang[q["lang"]][q["concept"]][q["difficulty"]] += 1
    lines = ["# خريطة التغطية — رياضيات أولى ترم أول", ""]
    for lang, label in (("ar", "العربي"), ("en", "الإنجليزي")):
        lines += [f"## النسخة {label}", "",
                  "| المفهوم | سهل مطلوب/موجود | متوسط | صعب | الإجمالي |", "|---|---|---|---|---|"]
        tot = 0
        for c, need in COVERAGE.items():
            h = per_lang.get(lang, {}).get(c, {})
            tot += sum(h.values())
            lines.append(f"| {c} | {need['easy']}/{h.get('easy', 0)} | {need['medium']}/{h.get('medium', 0)} | "
                         f"{need['hard']}/{h.get('hard', 0)} | {sum(h.values())} |")
        lines += ["", f"إجمالي {label}: **{tot}** سؤال.", ""]
    open(f"{OUT}/coverage-report.md", "w").write("\n".join(lines) + "\n")
    print(json.dumps({"questions": len(bank), "concepts": len(COVERAGE),
                      "audit_rows": len(audit)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
