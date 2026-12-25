#!/usr/bin/env python3
"""مولّد رياضيات أولى ابتدائي — الترم الثاني (١٠٠ سؤال: ٥٠ عربي + ٥٠ إنجليزي).

كل سؤال مؤلَّف من مفهوم الدرس: الرسم بيتولّد بكود، والإجابة بتتحسب بقاعدة
مسجّلة مع السؤال. مفيش نسخ من الكتاب — الكتاب مصدر المفهوم والإجابة بس.
"""
import importlib.util, json, os, random, math

OUT = "/downloads/exam_night/docs/rebuild/g1_math_t2"
os.makedirs(OUT, exist_ok=True)

spec = importlib.util.spec_from_file_location("g", "/workspace/authored_gen.py")
g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
ar = g.ar

STRUCT = {
  "grade": 1, "term": 2, "subject": "math",
  "units": [
    {"unit": "الفصل العاشر", "title": "أشكال مختلفة", "concepts": ["تمييز الأشكال المجسمة", "تكوين أشكال من مجموعة أشكال"]},
    {"unit": "الفصل الحادي عشر", "title": "كيف نقارن؟", "concepts": ["مقارنة السعة (أكثر/أقل)", "ترتيب الأوعية حسب الكمية"]},
    {"unit": "الفصل الثاني عشر", "title": "الجمع بتكوين ١٠", "concepts": ["الجمع حتى ٢٠ بتكوين ١٠", "جمع ثلاثة أعداد حتى ٢٠"]},
    {"unit": "الفصل الثالث عشر", "title": "الطرح باستخدام ١٠", "concepts": ["الطرح حتى ٢٠ باستخدام ١٠"]},
    {"unit": "الفصل الرابع عشر", "title": "الآحاد والعشرات والمئات", "concepts": ["تكوين العشرات", "الآحاد والعشرات", "المئات"]},
    {"unit": "الفصل الخامس عشر", "title": "تكوين أشكال", "concepts": ["تكوين أشكال من أشكال صغيرة"]},
    {"unit": "الفصل السادس عشر", "title": "ما الوقت؟", "concepts": ["الساعة الكاملة", "الساعة والنصف"]},
    {"unit": "الفصل السابع عشر", "title": "الجمع والطرح", "concepts": ["مسائل كلامية بالجمع والطرح", "الترتيب والموقع في المسائل"]},
  ],
}
NEEDS_IMAGE = {"الساعة الكاملة", "الساعة والنصف", "تكوين أشكال من أشكال صغيرة"}
PLAN = {"تمييز الأشكال المجسمة": 6, "تكوين أشكال من مجموعة أشكال": 6,
        "مقارنة السعة (أكثر/أقل)": 6, "ترتيب الأوعية حسب الكمية": 6,
        "الجمع حتى ٢٠ بتكوين ١٠": 8, "جمع ثلاثة أعداد حتى ٢٠": 8,
        "الطرح حتى ٢٠ باستخدام ١٠": 8, "تكوين العشرات": 6,
        "الآحاد والعشرات": 6, "المئات": 6, "تكوين أشكال من أشكال صغيرة": 6,
        "الساعة الكاملة": 8, "الساعة والنصف": 8,
        "مسائل كلامية بالجمع والطرح": 6, "الترتيب والموقع في المسائل": 6}

SHAPES = ["الكرة", "الأسطوانة", "المكعب", "متوازي المستطيلات"]
EN_SHAPE = {"الكرة": "sphere", "الأسطوانة": "cylinder", "المكعب": "cube", "متوازي المستطيلات": "cuboid"}
OBJECTS = {"الكرة": ("كرة القدم", "a football"), "الأسطوانة": ("علبة العصير", "a juice can"),
           "المكعب": ("حجر النرد", "a dice"), "متوازي المستطيلات": ("علبة الكبريت", "a matchbox")}


def num_opts(ans, rng, spread=(1, 2, 3)):
    ds = []
    for d in spread:
        v = ans + d
        if v != ans and v not in ds:
            ds.append(v)
        if len(ds) >= 2:
            break
    while len(ds) < 2:
        ds.append(ans - (len(ds) + 1))
    o = [ans] + ds[:2]
    rng.shuffle(o)
    return [ar(x) for x in o], ar(ans)


def clock2(hour, half, size=280):
    c = size / 2; r_out = c - 4
    p = ['<svg width="%d" height="%d" viewBox="0 0 %d %d">' % (size, size, size, size),
         '<circle cx="%s" cy="%s" r="%s" fill="#fff" stroke="#1E293B" stroke-width="5"/>' % (c, c, r_out)]
    for k in range(1, 13):
        a = math.radians(k * 30 - 90)
        p.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#94A3B8" stroke-width="3"/>' %
                 (c + (r_out - 9) * math.cos(a), c + (r_out - 9) * math.sin(a),
                  c + (r_out - 19) * math.cos(a), c + (r_out - 19) * math.sin(a)))
        p.append('<text x="%.1f" y="%.1f" text-anchor="middle" dominant-baseline="central" font-size="21" '
                 'font-weight="700" fill="#0F172A" font-family="DejaVu Sans">%s</text>' %
                 (c + (r_out - 36) * math.cos(a), c + (r_out - 36) * math.sin(a), ar(k)))
    p.append('<line x1="%s" y1="%s" x2="%s" y2="%.1f" stroke="#475569" stroke-width="5" stroke-linecap="round"/>' %
             (c, c, c, c + (r_out - 72) if half else c - (r_out - 72)))
    ha = math.radians((hour + (0.5 if half else 0)) * 30 - 90)
    p.append('<line x1="%s" y1="%s" x2="%.1f" y2="%.1f" stroke="#0F172A" stroke-width="13" stroke-linecap="round"/>' %
             (c, c, c + (r_out - 92) * math.cos(ha), c + (r_out - 92) * math.sin(ha)))
    p.append('<circle cx="%s" cy="%s" r="8" fill="#0F172A"/></svg>' % (c, c))
    return "".join(p)


def gen(concept, i, lang):
    A = lang == "ar"
    rng = random.Random("%s-%d-%s" % (concept, i, lang))

    if concept == "تمييز الأشكال المجسمة":
        shape = SHAPES[i % 4]
        obj_ar, obj_en = OBJECTS[shape]
        others = [s for s in SHAPES if s != shape]
        rng.shuffle(others)
        if A:
            stem = "أي شكل يشبه %s؟" % obj_ar
            o = [shape, others[0], others[1]]; rng.shuffle(o)
            return stem, o, shape, "الشكل المجسم المطابق لـ%s هو %s" % (obj_ar, shape), None
        stem = "Which shape looks like %s?" % obj_en
        o = [EN_SHAPE[shape], EN_SHAPE[others[0]], EN_SHAPE[others[1]]]; rng.shuffle(o)
        return stem, o, EN_SHAPE[shape], "%s is a %s" % (obj_en, EN_SHAPE[shape]), None

    if concept == "تكوين أشكال من مجموعة أشكال":
        a, b = rng.randint(2, 5), rng.randint(2, 5)
        tot = a + b
        stem = ("في المجموعة %s مكعبات و%s أسطوانات. كم شكلًا في المجموعة؟" % (ar(a), ar(b)) if A
                else "There are %d cubes and %d cylinders. How many shapes in all?" % (a, b))
        o, ans = num_opts(tot, rng)
        return stem, o, ans, "%d + %d = %d" % (a, b, tot), None

    if concept == "مقارنة السعة (أكثر/أقل)":
        a, b = rng.sample(range(2, 9), 2)
        more = a > b
        if A:
            stem = "وعاء أ فيه %s أكواب ماء ووعاء ب فيه %s أكواب. أي الوعاءين فيه ماء أكثر؟" % (ar(a), ar(b))
            return stem, ["أ", "ب", "متساويان"], ("أ" if more else "ب"), "%d > %d ⇒ الوعاء %s أكثر" % (max(a, b), min(a, b), "أ" if more else "ب"), None
        stem = "Jar A has %d cups of water and jar B has %d cups. Which jar has more water?" % (a, b)
        ans = "A" if more else "B"
        return stem, ["A", "B", "They are equal"], ans, "%d > %d so jar %s has more" % (max(a, b), min(a, b), ans), None

    if concept == "ترتيب الأوعية حسب الكمية":
        v = rng.sample(range(1, 8), 3)
        order = sorted(range(3), key=lambda k: v[k])
        letters = ["أ", "ب", "ج"] if A else ["A", "B", "C"]
        sep = "، " if A else ", "
        ans = sep.join(letters[k] for k in order)
        stem = ("رتّب الأوعية من الأقل إلى الأكثر: أ فيه %s، ب فيه %s، ج فيه %s." % (ar(v[0]), ar(v[1]), ar(v[2])) if A
                else "Order the jars from least to most: A has %d, B has %d, C has %d." % (v[0], v[1], v[2]))
        perms = [ans]
        for k in range(3):
            p = sep.join(letters[j] for j in [k, (k + 1) % 3, (k + 2) % 3])
            if p not in perms:
                perms.append(p)
        o = perms[:3]; rng.shuffle(o)
        return stem, o, ans, "ترتيب %s تصاعديًا" % (v,), None

    if concept == "الجمع حتى ٢٠ بتكوين ١٠":
        a = rng.randint(6, 9); b = rng.randint(2, 9)
        tot = a + b
        stem = ("%s + %s = ؟" % (ar(a), ar(b)) if A else "%d + %d = ?" % (a, b))
        o, ans = num_opts(tot, rng)
        rule = ("%d + %d = %d (تكوين ١٠: %d + %d = 10 ثم 10 + %d = %d)" % (a, b, tot, a, 10 - a, b - (10 - a), tot) if A
                else "%d + %d = %d (make ten: %d + %d = 10, then 10 + %d = %d)" % (a, b, tot, a, 10 - a, b - (10 - a), tot))
        return stem, o, ans, rule, None

    if concept == "جمع ثلاثة أعداد حتى ٢٠":
        a, b, c = rng.randint(2, 6), rng.randint(2, 6), rng.randint(1, 4)
        tot = a + b + c
        stem = ("%s + %s + %s = ؟" % (ar(a), ar(b), ar(c)) if A else "%d + %d + %d = ?" % (a, b, c))
        o, ans = num_opts(tot, rng)
        return stem, o, ans, "%d + %d + %d = %d" % (a, b, c, tot), None

    if concept == "الطرح حتى ٢٠ باستخدام ١٠":
        a = rng.randint(11, 19); b = rng.randint(2, 9)
        tot = a - b
        stem = ("%s − %s = ؟" % (ar(a), ar(b)) if A else "%d − %d = ?" % (a, b))
        o, ans = num_opts(tot, rng)
        return stem, o, ans, "%d − %d = %d" % (a, b, tot), None

    if concept == "تكوين العشرات":
        a = rng.randint(1, 9); b = 10 - a
        stem = ("١٠ = %s + ؟" % ar(a) if A else "10 = %d + ?" % a)
        o, ans = num_opts(b, rng)
        return stem, o, ans, "10 − %d = %d" % (a, b), None

    if concept == "الآحاد والعشرات":
        n = rng.randint(11, 19)
        t, u = n // 10, n % 10
        if i % 2 == 0:
            stem = ("في العدد %s: ما عدد الآحاد؟" % ar(n) if A else "In the number %d, how many ones?" % n)
            o, ans = num_opts(u, rng)
            return stem, o, ans, ("%d = %d عشرات + %d آحاد" % (n, t, u) if A else "%d = %d tens + %d ones" % (n, t, u)), None
        stem = ("%s = ١٠ + ؟" % ar(n) if A else "%d = 10 + ?" % n)
        o, ans = num_opts(u, rng)
        return stem, o, ans, "%d − 10 = %d" % (n, u), None

    if concept == "المئات":
        h = rng.randint(1, 9)
        if i % 2 == 0:
            stem = ("%s = ؟ مئات" % ar(h * 100) if A else "%d = ? hundreds" % (h * 100))
            o, ans = num_opts(h, rng)
            return stem, o, ans, "%d ÷ 100 = %d" % (h * 100, h), None
        stem = ("١٠٠ = ؟ عشرات" if A else "100 = ? tens")
        o, ans = num_opts(10, rng, spread=(1, 2))
        return stem, o, ans, "100 ÷ 10 = 10", None

    if concept == "تكوين أشكال من أشكال صغيرة":
        if i % 3 == 0:
            visual = g.mixed_shapes_svg(2, 0)
            stem = ("كم مثلثًا نحتاج لتكوين مربع؟" if A else "How many triangles make a square?")
            o, ans = num_opts(2, rng)
            return stem, o, ans, ("مثلثان متساويان يشكلان مربعًا" if A else "two equal triangles make a square"), visual
        if i % 3 == 1:
            visual = g.mixed_shapes_svg(3, 1)
            stem = ("كم مثلثًا في الشكل؟" if A else "How many triangles are in the picture?")
            o, ans = num_opts(3, rng)
            return stem, o, ans, ("نعدّ المثلثات في الرسم" if A else "count the triangles in the picture"), visual
        visual = g.mixed_shapes_svg(0, 4)
        stem = ("كم مربعًا صغيرًا في الشكل؟" if A else "How many small squares are in the picture?")
        o, ans = num_opts(4, rng)
        return stem, o, ans, ("نعدّ المربعات في الرسم" if A else "count the squares in the picture"), visual

    if concept == "الساعة الكاملة":
        h = (i % 12) + 1
        if A:
            o = [ar(h), ar((h % 12) + 1), ar(((h + 4) % 12) + 1)]
            rng.shuffle(o)
            return "كم الساعة؟", o, ar(h), "عقرب الساعة على %d وعقرب الدقايق على ١٢" % h, clock2(h, False)
        o = [str(h), str((h % 12) + 1), str(((h + 4) % 12) + 1)]
        rng.shuffle(o)
        return "What time is it?", o, str(h), "hour hand on %d, minute hand on 12" % h, clock2(h, False)

    if concept == "الساعة والنصف":
        h = (i % 12) + 1
        if A:
            ans = "%s و٣٠" % ar(h)
            o = [ans, ar(h), "%s و٣٠" % ar((h % 12) + 1)]
            rng.shuffle(o)
            return "كم الساعة؟", o, ans, "عقرب الساعة بين %d و%d وعقرب الدقايق على ٦ ⇒ %d:٣٠" % (h, (h % 12) + 1, h), clock2(h, True)
        ans = "%d:30" % h
        o = [ans, "%d:00" % h, "%d:30" % ((h % 12) + 1)]
        rng.shuffle(o)
        return "What time is it?", o, ans, "hour hand between %d and %d, minute hand on 6 so %d:30" % (h, (h % 12) + 1, h), clock2(h, True)

    if concept == "مسائل كلامية بالجمع والطرح":
        if i % 2 == 0:
            a, b = rng.randint(4, 9), rng.randint(2, 8)
            tot = a + b
            stem = ("مع سارة %s أقلام، وأعطتها أمها %s أقلام. كم قلمًا معها؟" % (ar(a), ar(b)) if A
                    else "Sara has %d pencils and gets %d more. How many now?" % (a, b))
            o, ans = num_opts(tot, rng)
            return stem, o, ans, "%d + %d = %d" % (a, b, tot), None
        a, b = rng.randint(11, 18), rng.randint(2, 9)
        tot = a - b
        stem = ("في الصندوق %s كرة، أخذنا منه %s. كم كرة بقيت؟" % (ar(a), ar(b)) if A
                else "We take %d balls out of %d, so how many are left?" % (b, a))
        o, ans = num_opts(tot, rng)
        return stem, o, ans, "%d − %d = %d" % (a, b, tot), None

    if concept == "الترتيب والموقع في المسائل":
        pos, behind = rng.randint(3, 9), rng.randint(2, 6)
        tot = pos + behind
        if A:
            stem = "مريم في الترتيب رقم %s من الأمام، ووراءها %s أشخاص. كم شخصًا في الصف؟" % (ar(pos), ar(behind))
        else:
            stem = "Mary is number %d in the line and %d are behind her. How many in all?" % (pos, behind)
        o, ans = num_opts(tot, rng)
        return stem, o, ans, "%d + %d = %d" % (pos, behind, tot), None

    raise SystemExit("concept without generator: " + concept)


DIFF = {6: "medium", 8: "hard"}


def build():
    items, audit = [], []
    n = 0
    for unit in STRUCT["units"]:
        for concept in unit["concepts"]:
            total = PLAN[concept]
            for lang in ("ar", "en"):
                for k in range(total // 2):
                    n += 1
                    qid = "B-G1-M-T2-%03d" % n
                    stem, options, answer, rule, visual = gen(concept, k, lang)
                    items.append({"id": qid, "grade": 1, "term": 2, "subject": "math",
                                  "lang": lang, "unit": unit["unit"], "concept": concept,
                                  "difficulty": DIFF[total], "stem": stem, "options": options,
                                  "answer": answer, "visual": visual or "", "origin": "authored_from_concept"})
                    audit.append({"id": qid, "concept": concept, "answer_rule": rule,
                                  "source_question_used": None, "generated_from": "concept"})
    json.dump(items, open(OUT + "/bank.json", "w"), ensure_ascii=False, indent=1)
    json.dump(STRUCT, open(OUT + "/structure.json", "w"), ensure_ascii=False, indent=1)
    with open(OUT + "/audit.jsonl", "w") as f:
        for a in audit:
            f.write(json.dumps(a, ensure_ascii=False) + "\n")
    cov = {}
    for it in items:
        cov.setdefault(it["concept"], {}).setdefault(it["lang"], 0)
        cov[it["concept"]][it["lang"]] += 1
    json.dump(cov, open(OUT + "/coverage.json", "w"), ensure_ascii=False, indent=1)
    print(json.dumps({"questions": len(items), "concepts": len(cov), "audit_rows": len(audit),
                      "ar": sum(1 for i in items if i["lang"] == "ar"),
                      "en": sum(1 for i in items if i["lang"] == "en"),
                      "with_visual": sum(1 for i in items if i["visual"])}, ensure_ascii=False))


if __name__ == "__main__":
    build()
