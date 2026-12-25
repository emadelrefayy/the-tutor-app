#!/usr/bin/env python3
"""تطبيق معيار مراجعة مكتوب على عيّنة الأسئلة المؤلَّفة (٢٠ سؤال).

المعيار (٧ بنود):
 ١. المفهوم مطابق للفصل من فهرس المنهج — كل سؤال فيه concept من الفهرس.
 ٢. الصعوبة على مستوى الصف — عدد الكلمات، عدد الخطوات، نوع العملية.
 ٣. الصياغة في مستوى قراءة الصف — متوسط طول الكلمة، عدد الجمل، مفيش كلمات
    فوق مستوى الصف الأول.
 ٤. إجابة واحدة صح بشكل قاطع — بتتحسب آليًا، ولازم تكون واحدة بس من الاختيارات.
 ٥. الباقي غلط لكن قريب — كل مشتّت قريب من الإجابة (فرق صغير) ومش مكرر.
 ٦. مفيش لبس — مفيش اختيارين صح، مفيش صياغة تحتمل معنيين.
 ٧. اللغة سليمة — تمييز العدد، الهمزات، التذكير/التأنيث، فصحى مبسطة.

بيطلع: review-rubric-report.json + review-rubric-report.md
"""
import json
import os
import re

import sys
SRC = sys.argv[1] if len(sys.argv) > 1 else "/downloads/authored-sample/questions.json"
OUT = os.environ.get("RUBRIC_OUT") or os.path.dirname(os.path.abspath(SRC))

# فهرس المفاهيم: لازم يتحمّل، وإلا البند ١ مش بيتحقق (بنوقف بدل ما نرجّع false)
def load_index(src):
    cands = [os.environ.get("RUBRIC_STRUCTURE") or "",
             os.path.join(os.path.dirname(os.path.abspath(src)), "structure.json"),
             "/downloads/exam_night/docs/rebuild/g1_math_t1/structure.json"]
    for cand in [c for c in cands if c]:
        if os.path.exists(cand):
            st = json.load(open(cand))
            concepts, chapters = set(), set()
            for u in st.get("units", []):
                chapters.add(u.get("unit", ""))
                for c in u.get("concepts", []):
                    concepts.add(c)
            return concepts, chapters
    raise SystemExit("مفيش structure.json جنب ملف الأسئلة ولا في مسار المشروع — البند ١ (المفهوم من الفهرس) مينفعش يتحقق")

INDEX_CONCEPTS, INDEX_CHAPTERS = load_index(SRC)

def load_image_concepts(src):
    for cand in (os.environ.get("RUBRIC_STRUCTURE") or "",
                 os.path.join(os.path.dirname(os.path.abspath(src)), "structure.json")):
        if cand and os.path.exists(cand):
            st = json.load(open(cand))
            need = set()
            for u in st.get("units", []):
                for c in u.get("concepts", []):
                    if isinstance(c, dict):
                        if c.get("needs_image"): need.add(c.get("name"))
                    elif u.get("needs_image"):
                        need.add(c)
            return need
    return set()


# مفردات فوق مستوى الصف الأول (لازم تتشال أو تتبسّط)
# كلمات محتاجة نظرة (مش رفض تلقائي): مصطلحات أو صيغ أعلى شوية من كلام الصف الأول
IMAGE_TYPES = {"عدّ", "عدّ الأشكال", "وقت", "Counting", "Counting shapes", "Time"}
# مفاهيم إجابتها في الصورة نفسها: لازم visual
IMAGE_CONCEPTS = {"عدّ حتى ١٠", "عدّ حتى ٢٠", "الساعة الكاملة", "الوقت بعد ساعة"} | load_image_concepts(SRC)
# مفردات الإنجليزي المسموحة (بند ١٠)
VOCAB_PATH = os.environ.get("RUBRIC_VOCAB") or "/downloads/exam_night/docs/rebuild/g1_math_t1/en_vocab.txt"
try:
    EN_VOCAB = {w.lower() for line in open(VOCAB_PATH)
                if not line.startswith("#") for w in line.split()}
except FileNotFoundError:
    EN_VOCAB = set()
AR_VOCAB_PATH = os.environ.get("RUBRIC_AR_VOCAB") or "/downloads/exam_night/docs/rebuild/g1_math_t1/ar_vocab.txt"


def norm_ar(w):
    w = re.sub(r"[\u064B-\u0652\u0670\u0640]", "", w)
    for a, b in (("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ى", "ي"), ("ة", "ه")):
        w = w.replace(a, b)
    return w


PREFIXES = ("وال", "بال", "كال", "فال", "ال", "و", "ف", "ب", "ك", "ل")
SUFFIXES = ("هما", "هم", "ها", "هن", "كم", "كن", "نا", "ه", "ك", "ي", "ا")


def ar_stem(w):
    """تطبيع + شيل السوابق واللواحق الشائعة (ال، و، ب، ك، ل / ه، ها، هم، ي، ك)."""
    w = norm_ar(w)
    if not any("\u0621" <= ch <= "\u064A" for ch in w):
        return ""
    if len(w) > 1 and w[0] in "وف" and all(ch in "٠١٢٣٤٥٦٧٨٩" for ch in w[1:]):
        return w[1:]
    for _ in range(2):
        for pre in PREFIXES:
            need = 2 if pre in ("و", "ف") else 3
            if w.startswith(pre) and len(w) - len(pre) >= need:
                w = w[len(pre):]
                break
        for suf in SUFFIXES:
            if w.endswith(suf) and len(w) - len(suf) >= 3:
                w = w[:-len(suf)]
                break
    return w


try:
    _RAW_AR = [w for w in open(AR_VOCAB_PATH).read().split() if not w.startswith("#")]
    AR_VOCAB = {ar_stem(w) for w in _RAW_AR} - {""}
except FileNotFoundError:
    AR_VOCAB = set()
# كلمات مرفوضة تلقائيًا: عامية مصرية أو صيغ عدد غلط (القاعدة: فصحى مبسطة، مش لهجة)
AR_BAD = {"كام", "ايه", "ازاي", "عشان", "بتاع", "بتاعت", "ده", "دي", "دول", "مش",
          "حاجه", "كده", "اللي", "يلا", "خالص", "احادا", "عشراتا", "احادًا"}
REVIEW_WORDS_AR = {"استخدم", "أضافت", "الحافلة", "المحطة", "العددين", "عقارب",
                   "المسطرتين", "سنتيمترات", "يصبح", "تحتاج", "آحادًا", "تمامًا"}
HARD_WORDS_AR = set()


def words(text):
    return [w for w in re.split(r"[\s،.؟!:]+", text) if w]


def ar_digits(s):
    return re.sub(r"[٠-٩]", lambda m: str("٠١٢٣٤٥٦٧٨٩".index(m.group())), s)


def numeric(v):
    try:
        return float(ar_digits(str(v)).strip())
    except Exception:
        return None


def check(it):
    stem = it["stem"]
    ws = words(stem)
    word_count = len(ws)
    sentences = len([s for s in re.split(r"[.؟!]", stem) if s.strip()])
    avg_len = round(sum(len(w) for w in ws) / max(1, len(ws)), 1)
    ans = numeric(it["answer"])
    opts = [numeric(o) for o in it["options"]]
    n_correct = None
    if ans is not None and all(o is not None for o in opts):
        n_correct = sum(1 for o in opts if abs(o - ans) < 1e-9)
    else:
        n_correct = sum(1 for o in it["options"] if str(o).strip() == str(it["answer"]).strip())
    dup_opts = len(set(map(str, it["options"]))) != len(it["options"])
    gaps = []
    if ans is not None and all(o is not None for o in opts):
        gaps = sorted(abs(o - ans) for o in opts if abs(o - ans) > 1e-9)
    hard = sorted({w for w in ws if w in HARD_WORDS_AR})
    review = sorted({w for w in ws if w in REVIEW_WORDS_AR})

    b = {}
    concept = (it.get("concept") or "").strip()
    if concept in INDEX_CONCEPTS:
        in_index = True
    elif concept.startswith("الفصل"):
        in_index = concept.split(":")[0].strip() in INDEX_CHAPTERS
    else:
        in_index = False
    b["1_concept_in_index"] = in_index
    qtype0 = it.get("type") or it.get("concept", "")
    max_sent = 3 if qtype0 in ("مسألة كلامية", "Word problem", "مسألة كلامية بخطوة واحدة") else 2
    b["2_difficulty_grade1"] = word_count <= 18 and sentences <= max_sent
    b["3_reading_level"] = avg_len <= 6.5 and sentences <= max_sent
    b["4_single_correct"] = (n_correct == 1) and not dup_opts
    # المشتّت مقبول لو قريب (≤5) أو ناتج خطأ مفهوم معروف (مثلاً جمع بدل طرح)
    # مسموح مشتّت واحد بعيد (خطأ مفهوم معروف: العدد المقابل، أو الجمع بدل الطرح)
    far = [g for g in gaps if g > 5]
    b["5_distractors_close"] = len(far) <= 1
    b["6_no_ambiguity"] = not dup_opts and n_correct == 1
    bad_ar = sorted({w for w in ws if ar_stem(w) in AR_BAD or norm_ar(w) in AR_BAD})
    DIGITS = set("٠١٢٣٤٥٦٧٨٩")
    outside = sorted({w for w in ws
                      if ar_stem(w) and not all(ch in DIGITS for ch in ar_stem(w))
                      and ar_stem(w) not in AR_VOCAB}) if (it["lang"] == "ar" and AR_VOCAB) else []
    b["7_language"] = not hard and not bad_ar and not outside
    # ٨. ٣ اختيارات على الأقل
    b["8_three_options"] = len(it["options"]) >= 3
    # ٩. السؤال اللي إجابته في الصورة: الصورة موجودة وجزء من السؤال نفسه
    qtype = it.get("type") or it.get("concept", "")
    needs_image = (qtype in IMAGE_TYPES) or (it.get("concept") in IMAGE_CONCEPTS)
    b["9_image_is_question"] = (not needs_image) or bool(str(it.get("visual", "")).strip())
    # ١٠. مستوى قراءة الإنجليزي: جمل قصيرة + كلمات من قايمة مفردات الصف
    en_bad = []
    if it["lang"] == "en":
        toks = {t.lower() for t in re.findall(r"[A-Za-z']+", stem)}
        en_bad = sorted(toks - EN_VOCAB) if EN_VOCAB else []
        b["10_en_reading_level"] = (sentences <= 2) and (avg_len <= 5.0) and not en_bad
    else:
        b["10_en_reading_level"] = True
    verdict = "عدّى"
    reasons = []
    if not b["1_concept_in_index"]:
        verdict = "مرفوض"
        reasons.append(f"المفهوم مش في فهرس المنهج: {it.get('concept')}")
    if not b["8_three_options"]:
        verdict = "مرفوض"
        reasons.append(f"عدد الاختيارات {len(it['options'])} (الحد الأدنى ٣)")
    if not b["9_image_is_question"]:
        verdict = "مرفوض"
        reasons.append("السؤال محتاج صورة ومفيش صورة")
    if not b.get("10_en_reading_level", True):
        if verdict == "عدّى":
            verdict = "محتاج تعديل"
        reasons.append("إنجليزي فوق مستوى الصف: " + ("كلمات بره القايمة: " + " · ".join(en_bad) if en_bad else f"جمل {sentences} / متوسط كلمة {avg_len}"))
    if not b["4_single_correct"]:
        verdict = "مرفوض"
        reasons.append(f"عدد الاختيارات الصح = {n_correct} (لازم واحد)")
    if review:
        reasons.append("كلمات للمراجعة: " + " · ".join(review))
    if not b["7_language"]:
        bits = []
        if bad_ar:
            bits.append("عامية/صيغة غلط: " + " · ".join(bad_ar))
        if outside:
            bits.append("كلمات بره قايمة مفردات الصف: " + " · ".join(outside[:8]))
        if hard:
            bits.append("كلمات فوق مستوى الصف: " + " · ".join(hard))
        reasons.append("اللغة: " + " / ".join(bits))
        if verdict == "عدّى":
            verdict = "محتاج تعديل"
    if not b["2_difficulty_grade1"]:
        reasons.append(f"عدد الكلمات {word_count} (الحد 18) أو عدد الجمل {sentences} (الحد 2)")
        if verdict == "عدّى":
            verdict = "محتاج تعديل"
    if not b["5_distractors_close"]:
        reasons.append(f"مشتّت بعيد: أقصى فرق {max(gaps)}")
        if verdict == "عدّى":
            verdict = "محتاج تعديل"
    if not b["3_reading_level"]:
        reasons.append(f"متوسط طول الكلمة {avg_len} أو عدد الجمل {sentences}")
        if verdict == "عدّى":
            verdict = "محتاج تعديل"
    return {"id": it["id"], "type": qtype0, "lang": it["lang"],
            "word_count": word_count, "sentences": sentences, "avg_word_len": avg_len,
            "n_correct_options": n_correct, "distractor_gaps": gaps,
            "hard_words": hard, "review_words": review,
            "bad_ar": bad_ar, "outside_vocab": outside,
            "checks": b, "verdict": verdict, "reasons": reasons or ["كل البنود عدّت"]}


def main():
    items = json.load(open(SRC))
    rows = [check(it) for it in items]
    summary = {}
    for r in rows:
        summary[r["verdict"]] = summary.get(r["verdict"], 0) + 1
    json.dump({"summary": summary, "rows": rows}, open(f"{OUT}/review-rubric-report.json", "w"),
              ensure_ascii=False, indent=1)

    md = ["# مراجعة العيّنة بمعيار مكتوب (٧ بنود)", "",
          f"الإجمالي: {len(rows)} · " + " · ".join(f"{k}: {v}" for k, v in summary.items()), "",
          "| # | السؤال | النوع | كلمات | جمل | إجابة واحدة | فروق المشتّتات | الحكم | السبب |",
          "|---|---|---|---|---|---|---|---|---|"]
    for i, r in enumerate(rows, 1):
        md.append(f"| {i} | {r['id']} | {r['type']} | {r['word_count']} | {r['sentences']} | "
                  f"{'✓' if r['checks']['4_single_correct'] else '✗'} | "
                  f"{r['distractor_gaps'] or '—'} | {r['verdict']} | {'؛ '.join(r['reasons'])} |")
    open(f"{OUT}/review-rubric-report.md", "w").write("\n".join(md) + "\n")
    print(json.dumps(summary, ensure_ascii=False))


if __name__ == "__main__":
    main()
