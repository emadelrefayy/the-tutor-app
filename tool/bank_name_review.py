#!/usr/bin/env python3
"""مراجعة أعمق لتسميات القاعدة ٢ اللي اتقال عليها «نaming» بس بكلمات مشتركة.

الفاحص الأصلي بيقول «نaming» لو الاسم والكتاب بينهم كلمتين مشتركتين، وده بيطلع
إيجابيات كاذبة كتير (كلمة «الفصل» + رقم). هنا بنقارن المحتوى نفسه:

  * توحيد الأرقام العربية/الهندية والحروف (أ/إ/آ، ى/ي، ة/ه) وشيل التشكيل.
  * شيل الكلمات العامة (الفصل، الوحدة، الدرس، المفهوم، نشاط، تدريبات...).
  * مطابقة رقم الفصل/الوحدة لو الاتنين فيهم رقم.
  * نسبة تغطية كلمات الاسم في عنوان الكتاب.

النتيجة: confirmed (نفس المحتوى، الاسم بس مختلف) أو needs_human.

    python3 tool/bank_name_review.py [--cache /workspace/pack_v99.json]
"""
import argparse
import csv
import importlib.util
import json
import os
import re
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("bqc", os.path.join(HERE, "bank_quality_check.py"))
bqc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bqc)

AR_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
DIACRITICS = re.compile(r"[\u0617-\u061A\u064B-\u0652\u0670\u0640]")
LETTERS = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ئ": "ي",
                         "ؤ": "و", "ة": "ه", "ﻻ": "لا"})

# كلمات مش بتحمل محتوى — بتشترك بين كل الفصول فبتعمل تطابق كاذب.
GENERIC = {
    "الفصل", "فصل", "الوحده", "وحده", "الدرس", "درس", "المفهوم", "مفهوم", "نشاط",
    "تدريبات", "تمرين", "تمارين", "مراجعه", "تقويم", "تقيم", "تقييم",
    "في", "من", "علي", "عن", "مع", "ما", "هو", "هي",
    "unit", "chapter", "lesson", "the", "a", "an", "of", "and", "in", "to",
    "part", "section", "review", "activity",
}


def norm_text(s):
    if not s:
        return ""
    s = s.translate(AR_DIGITS).translate(LETTERS)
    s = DIACRITICS.sub("", s)
    s = s.lower()
    s = re.sub(r"[^\w\u0600-\u06FF]+", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def tokens(s):
    return [t for t in norm_text(s).split() if t and t not in GENERIC and len(t) > 1]


ORDINALS = {"الاول": 1, "الثاني": 2, "الثالث": 3, "الرابع": 4, "الخامس": 5,
            "السادس": 6, "السابع": 7, "الثامن": 8, "التاسع": 9, "العاشر": 10,
            "الحادي": 11, "الثاني عشر": 12, "الثالث عشر": 13}


def chapter_no(s):
    t = norm_text(s)
    m = re.search(r"(?:الفصل|الوحده|وحده|unit|chapter|lesson|الدرس)\s*(\d+)", t)
    if m:
        return int(m.group(1))
    m = re.search(r"(?:الفصل|الوحده|وحده|unit|chapter|lesson|الدرس)\s+(.+)", t)
    if m:
        rest = m.group(1).strip()
        for word, num in ORDINALS.items():
            if rest.startswith(word):
                return num
    return None


def coverage(a_tokens, b_tokens):
    """كام في المية من كلمات الاسم موجودة في عنوان الكتاب (مع تجذيع بسيط للعربي)."""
    if not a_tokens:
        return 0.0
    bset = set(b_tokens)
    bstems = {t[:5] for t in b_tokens if len(t) >= 5}
    hit = 0
    for t in a_tokens:
        if t in bset or (len(t) >= 5 and t[:5] in bstems):
            hit += 1
    return hit / len(a_tokens)


def judge(bank_name, book_title):
    """(verdict, score, reason)"""
    a, b = tokens(bank_name), tokens(book_title)
    if not a:
        return "needs_human", 0.0, "اسم السؤال مفيهوش كلمات محتوى"
    if not b:
        return "needs_human", 0.0, "عنوان الكتاب مفيهوش كلمات محتوى"
    cov = coverage(a, b)
    cov_back = coverage(b, a)
    na, nb = chapter_no(bank_name), chapter_no(book_title)
    same_no = (na is not None and nb is not None and na == nb)
    diff_no = (na is not None and nb is not None and na != nb)
    score = round((cov + cov_back) / 2, 3)
    if diff_no:
        return "needs_human", score, f"رقم مختلف: السؤال {na} والكتاب {nb}"
    if na is not None and nb is None:
        return "needs_human", score, "السؤال فيه رقم فصل والكتاب لأ"
    if norm_text(bank_name) == norm_text(book_title):
        return "same_label", 1.0, "نفس الاسم بعد توحيد الأرقام والحروف — مش عيب أصلًا"
    content_words = [t for t in a if not t.isdigit() and t not in ORDINALS]
    if not content_words:
        return "needs_human", score, "الاسم كله أرقام/ترتيب من غير كلمة محتوى"
    if cov == 1.0:
        return "confirmed", score, "كل كلمات الاسم موجودة في عنوان الكتاب"
    if cov >= 0.75 and same_no:
        return "confirmed", score, "تغطية عالية + نفس رقم الفصل"
    return "needs_human", score, f"تغطية {cov:.2f} / عكسي {cov_back:.2f}"



def original_titles():
    """{عنوان مطبّع: النص الأصلي} من كل ملفات الفهرس — عشان الخريطة تكتب نص الكتاب
    الحقيقي مش الشكل المطبّع (اللي بيشيل الهمزات والتاء المربوطة)."""
    root = "/downloads"
    table = {}
    dirs = [os.path.join(root, "term1_index", "books"), os.path.join(root, "term2_index")]
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for name in os.listdir(d):
            if not name.endswith(".json"):
                continue
            try:
                data = json.load(open(os.path.join(d, name)))
            except Exception:
                continue
            def put(text):
                if not text:
                    return
                n = bqc.norm(text)
                if n and n not in table:
                    table[n] = text
            for ch in data.get("chapters") or []:
                put(ch.get("chapter")); put(ch.get("title"))
                if ch.get("chapter") and ch.get("title"):
                    put(f"{ch['chapter']}: {ch['title']}")
            for un in data.get("units") or []:
                put(un.get("unit")); put(un.get("title"))
                if un.get("unit") and un.get("title"):
                    put(f"{un['unit']}: {un['title']}")
                for les in un.get("lessons") or un.get("items") or []:
                    put(les.get("title")); put(les.get("lesson")); put(les.get("name"))
    return table

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default="/workspace/pack_v99.json")
    ap.add_argument("--out", default="docs/bank-quality")
    args = ap.parse_args()

    data = bqc.fetch_pack(args.cache)
    by = {q["id"]: q for q in data["questions"]}
    books, merged, by_file = bqc.load_index()
    originals = original_titles()

    rows = []
    with open(os.path.join(args.out, "rule2-naming.csv"), newline="") as f:
        cases = list(csv.DictReader(f))
    for case in cases:
        q = by.get(case["question_id"])
        if not q:
            continue
        key = (q.get("grade"), q.get("term"), q.get("subject_id"))
        book = by_file.get((q.get("source_book") or "").strip()) or books.get(key)
        pool = book["titles"] if book else merged.get((q.get("grade"), q.get("term")), set())
        if not pool:
            continue
        unit, lesson = q.get("unit") or "", q.get("lesson") or ""
        unit_n, lesson_n = bqc.norm(unit), bqc.norm(lesson)
        failing = []
        if not bqc.in_index(unit_n, pool):
            failing.append(("unit", unit))
        if not (bqc.in_index(lesson_n, pool) or lesson_n in unit_n or unit_n in lesson_n):
            failing.append(("lesson", lesson))
        if not failing:
            continue
        # بنقارن الحقل اللي فشل فعلًا مع أقرب عنوان في الكتاب
        field, bank_name = max(failing, key=lambda x: len(tokens(x[1])))
        best = (0.0, None)
        for title in pool:
            sc = coverage(tokens(bank_name), tokens(title))
            if sc > best[0]:
                best = (sc, title)
        if best[1] is None:
            continue
        title = best[1]
        verdict, score, reason = judge(bank_name, title)
        title_orig = originals.get(title, title)
        rows.append({"question_id": q["id"], "grade": q.get("grade"),
                     "subject": q.get("subject_id"), "field": field,
                     "bank_name": bank_name, "book_title": title_orig,
                     "score": score, "verdict": verdict, "reason": reason})

    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "name-review.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["question_id", "grade", "subject", "field",
                                          "bank_name", "book_title", "score",
                                          "verdict", "reason"])
        w.writeheader()
        w.writerows(sorted(rows, key=lambda r: (r["verdict"], -r["score"])))

    confirmed = [r for r in rows if r["verdict"] == "confirmed"]
    with open(os.path.join(args.out, "name-map-confirmed.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "field", "old_value", "new_value"])
        for r in confirmed:
            w.writerow([r["question_id"], r["field"], r["bank_name"], r["book_title"]])

    verdicts = Counter(r["verdict"] for r in rows)
    summary = {"naming_cases_in_checker": len(cases), "reviewed": len(rows),
               "confirmed": verdicts.get("confirmed", 0),
               "needs_human": verdicts.get("needs_human", 0),
               "questions_confirmed": len({r["question_id"] for r in confirmed})}
    json.dump(summary, open(os.path.join(args.out, "name-review.json"), "w"),
              ensure_ascii=False, indent=2)
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
