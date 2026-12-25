#!/usr/bin/env python3
"""اختبار ذاتي للمعيار: حالات غلط معروفة لازم كلها تتقبض.

لو حالة واحدة من حالات الغلط عدّت، يبقى المعيار نفسه بايظ — مش السؤال.
وفيه حالة تحكم سليمة: لو اتقبضت، يبقى المعيار بيرفض الصح كمان.
الاستخدام:  python3 rubric_selftest.py [مسار rubric_review.py]
"""
import importlib.util
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "rubric_review.py")
STRUCT = os.environ.get("RUBRIC_STRUCTURE") or os.path.join(HERE, "structure.json")
if not os.path.exists(STRUCT):
    STRUCT = "/downloads/exam_night/docs/rebuild/g1_math_t1/structure.json"
VOCAB = os.environ.get("RUBRIC_VOCAB") or os.path.join(HERE, "en_vocab.txt")
if not os.path.exists(VOCAB):
    VOCAB = "/downloads/exam_night/docs/rebuild/g1_math_t1/en_vocab.txt"
os.environ["RUBRIC_STRUCTURE"] = STRUCT
os.environ["RUBRIC_VOCAB"] = VOCAB

sys.argv = ["rubric_review.py", STRUCT]
spec = importlib.util.spec_from_file_location("rr", RR)
rr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rr)

GOOD_AR = {"id": "T-GOOD-AR", "lang": "ar", "type": "عدّ", "concept": "عدّ حتى ١٠",
           "difficulty": "سهل", "stem": "كم كرة زرقاء في الصورة؟",
           "options": ["٢", "٣", "٤"], "answer": "٢",
           "visual": "<svg width='10' height='10'></svg>"}
GOOD_EN = {"id": "T-GOOD-EN", "lang": "en", "type": "Counting", "concept": "عدّ حتى ١٠",
           "difficulty": "easy", "stem": "How many blue balls?",
           "options": ["2", "3", "4"], "answer": "2",
           "visual": "<svg width='10' height='10'></svg>"}


def bad(**kw):
    q = dict(GOOD_AR)
    q.update(kw)
    return q


CASES = [
    ("مفهوم مش في الفهرس", bad(id="T-1", concept="مفهوم مخترع مش في المنهج"), "1_concept_in_index"),
    ("اختيارين بس", bad(id="T-2", options=["٢", "٣"], answer="٢"), "8_three_options"),
    ("سؤال محتاج صورة ومفيش صورة", bad(id="T-3", visual=""), "9_image_is_question"),
    ("إنجليزي ٣ جمل + كلمة بره القايمة",
     dict(GOOD_EN, id="T-4", stem="How many blue balls do you see here? Look carefully. Count them.",
          options=["2", "3", "4"], answer="2"), "10_en_reading_level"),
    ("اختيارات مكررة ٢/٢/٣", bad(id="T-5", options=["٢", "٢", "٣"], answer="٢"), "4_single_correct"),
    ("إجابتين صح", bad(id="T-6", options=["٢", "٢", "٥"], answer="٢"), "4_single_correct"),
    ("سؤال عربي ٢٥ كلمة",
     bad(id="T-7", stem="كم كرة زرقاء في الصورة التي أمامك الآن في هذا السؤال الطويل جدا والذي فيه كلمات كثيرة جدا للصف الأول الابتدائي هنا؟",
         options=["٢", "٣", "٤"], answer="٢"), "2_difficulty_grade1"),
    ("مشتّتات بعيدة جدا", bad(id="T-8", options=["٢", "٥٠", "٦٠"], answer="٢"), "5_distractors_close"),
    ("عامية مصرية في السؤال", bad(id="T-9", stem="كام كرة زرقاء في الصورة؟"), "7_language"),
    ("كلمة بره قايمة مفردات الصف", bad(id="T-10", stem="كم كرة زرقاء في المشهد؟"), "7_language"),
]

fails = []
rows = []
for name, q, expect in CASES:
    r = rr.check(q)
    caught = r["verdict"] != "عدّى" and r["checks"].get(expect) is False
    rows.append((name, expect, r["verdict"], "✅ اتقبض" if caught else "❌ عدّى"))
    if not caught:
        fails.append(name)

for name, q in (("حالة تحكم عربية سليمة", GOOD_AR), ("حالة تحكم إنجليزية سليمة", GOOD_EN)):
    r = rr.check(q)
    ok = r["verdict"] == "عدّى"
    rows.append((name, "كل البنود", r["verdict"], "✅ عدّى زي المتوقع" if ok else "❌ المعيار رفض حالة سليمة"))
    if not ok:
        fails.append(name)

print(f"| الحالة | البند المتوقع يقبضها | الحكم | النتيجة |")
print("|---|---|---|---|")
for row in rows:
    print("| " + " | ".join(row) + " |")
print()
print(f"الحالات: {len(rows)} · نجحت: {len(rows)-len(fails)} · فشلت: {len(fails)}")
if fails:
    print("المعيار نفسه بايظ — الحالات اللي عدّت: " + " · ".join(fails))
    raise SystemExit(1)
print("المعيار سليم: كل حالة غلط اتقبضت، وحالات التحكم عدّت.")
