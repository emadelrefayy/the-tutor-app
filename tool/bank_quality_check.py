#!/usr/bin/env python3
"""فاحص جودة بنك الأسئلة — تنفيذ docs/db-quality-plan.md على الباقة النشطة.

قراءة بس: مفيش أي كتابة على السيرفر. بيقرا الأسئلة من الباقة النشطة،
وبيطبّق القواعد الخمسة اللي في الخطة، وبيطلع تقرير + قائمة عيوب.

    python3 tool/bank_quality_check.py [--cache /tmp/pack_v99.json]

اللي مش قابل للتحقق (زي الجملة المصدر لو مش متخزنة، أو فهرس كتاب مش موجود)
بيتعدّ لوحده في التقرير، مش بيتعدّى بصمت ومش بيتحسب عيب.
"""
import argparse
import csv
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from collections import Counter, defaultdict

URL = "https://igsypezujfzumipfncmy.supabase.co"
SK = os.environ.get("SUPABASE_SERVICE_ROLE") or open(
    "/home/sandbox/.vault/supabase-service-role-the-tutor-f66c7e/password").read().strip()

EDITION_MISMATCH_BOOKS = set()
_ed_path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                        "docs", "bank-quality", "book-editions.json")
if os.path.exists(_ed_path):
    _ed = json.load(open(_ed_path))["books"]
    EDITION_MISMATCH_BOOKS = {name for name, info in _ed.items()
                              if info.get("year") == "2025/2026"}

COLS = ("id,grade,term,subject_id,unit,lesson,kind,prompt,options,correct_index,"
        "accepted_indices,source_kind,source_book,source_page,explanation,lang")


def get(path):
    req = urllib.request.Request(URL + path, method="GET")
    req.add_header("apikey", SK)
    req.add_header("Authorization", "Bearer " + SK)
    req.add_header("Accept-Profile", "v2")
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def fetch_pack(cache, pack_file=None):
    if pack_file:
        # نسخة محلية (بعد تطبيق تعديل مثلًا) — عشان نتأكد من النتيجة قبل أي لمس للسيرفر.
        return json.load(open(pack_file))
    if cache and os.path.exists(cache):
        return json.load(open(cache))
    pack = get("/rest/v1/content_packs?select=id,version,label&is_active=is.true")[0]
    rows, offset, page = [], 0, 1000
    while True:
        chunk = get(f"/rest/v1/questions?select={COLS}&pack_id=eq.{pack['id']}"
                    f"&order=id&limit={page}&offset={offset}")
        rows.extend(chunk)
        if len(chunk) < page:
            break
        offset += page
    out = {"pack": pack, "questions": rows}
    if cache:
        json.dump(out, open(cache, "w"), ensure_ascii=False)
    return out


# ---------- تطبيع النص العربي ----------
DIACRITICS = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]")
NON_WORD = re.compile(r"[^\w\u0600-\u06FF]+")


def norm(text):
    s = text if isinstance(text, str) else ("" if text is None else str(text))
    s = DIACRITICS.sub("", s)
    s = s.replace("\u0640", "")          # تطويل
    s = re.sub(r"[إأآٱا]", "ا", s)
    s = s.replace("ى", "ي").replace("ة", "ه")
    s = NON_WORD.sub(" ", s)
    return re.sub(r"\s+", " ", s).strip().lower()


# ---------- فهارس الكتب (القاعدة ٢) ----------
AR_SUBJECTS = {
    "اللغة العربية": "arabic",
    "الرياضيات باللغة العربية": "math",
    "الرياضيات باللغة الإنجليزية": "math",
    "الرياضيات": "math",
    "اللغة الإنجليزية": "english",
    "العلوم": "science",
    "الدراسات الاجتماعية": "social_studies",
    "التربية الدينية الإسلامية": "islamic_religion",
    "التربية الدينية المسيحية": "christian",
    "تكنولوجيا المعلومات والاتصالات": "ict",
    "المهارات المهنية": "career_skills",
    "المهارات المهنيه": "career_skills",
}


def _subject_slug(*candidates):
    """اسم المادة زي ما البنك بيسجله: math / arabic / islamic_religion / english ..."""
    for c in candidates:
        if isinstance(c, str) and c.strip() in AR_SUBJECTS:
            return AR_SUBJECTS[c.strip()]
        if not c:
            continue
        t = str(c).strip().lower()
        t = t.replace(" ", "_")
        for suf in ("_ar", "_en", "_arabic", "_english"):
            if t.endswith(suf):
                t = t[: -len(suf)]
        if t in ("english", "arabic", "math", "science", "islamic_religion",
                 "christian", "social_studies", "ict", "career_skills", "german",
                 "french", "italian", "spanish"):
            return t
    return None


def load_assessment_registry():
    """سجل كتب التقييمات اللي عندنا فعلًا: (صف، ترم) → أسابيع، وكتب كاملة بعدد صفحاتها."""
    weeks = defaultdict(set)
    full_books = {}
    student_books = {}
    by_name = {}
    root = "/downloads/assess_islamic"
    if os.path.isdir(root):
        for name in os.listdir(root):
            m = re.match(r"Islamic_AR_Prim(\d)_TR(\d)_W(\d+)\.pdf$", name)
            if m:
                weeks[(int(m.group(1)), int(m.group(2)))].add(int(m.group(3)))
    root2 = "/downloads/assess"
    if os.path.isdir(root2):
        for name in os.listdir(root2):
            if not name.endswith(".pdf"):
                continue
            m = re.match(r"(\w+)_g(\d)_t(\d)_Assmt\.pdf$", name)
            if m:
                full_books[(int(m.group(2)), int(m.group(3)), m.group(1).lower())] = \
                    os.path.join(root2, name)
                continue
            m = re.match(r"(\w+)_[Aa][Rr]_prim(\d)_t(\d)_Assmt\.pdf$", name)
            if m:
                full_books[(int(m.group(2)), int(m.group(3)), m.group(1).lower())] = \
                    os.path.join(root2, name)
                by_name[name] = os.path.join(root2, name)
                continue
            # كتب التلميذ اللي البنك بيستشهد بيها — نتحقق منها ككتاب تلميذ
            # مش ككتاب تقييمات (زي Science_AR_prim6_TR1.pdf).
            m = re.match(r"(\w+)_[Aa][Rr]_prim(\d)_TR(\d)\.pdf$", name)
            if m:
                student_books[name] = (int(m.group(2)), int(m.group(3)),
                                       m.group(1).lower(), os.path.join(root2, name))
                by_name[name] = os.path.join(root2, name)
    return weeks, full_books, student_books, by_name


def pdf_pages(path):
    try:
        out = subprocess.run(["pdfinfo", path], capture_output=True, text=True).stdout
        for line in out.splitlines():
            if line.startswith("Pages:"):
                return int(line.split()[1])
    except Exception:
        pass
    return None


def load_index():
    """{(grade, term, subject): {"titles": set, "has_lessons": bool}} + merged {(grade,term)}
    + by_file {اسم ملف الكتاب: نفس الشكل} — عشان كل سؤال يتحقق من طبعة كتابه هو."""
    books = {}
    by_file = {}
    merged = defaultdict(set)
    root = "/downloads"

    def add_book(grade, term, subject, titles, has_lessons, spans):
        if grade is None or not titles:
            return
        merged[(grade, term)] |= titles
        if subject:
            key = (grade, term, subject)
            slot = books.setdefault(key, {"titles": set(), "has_lessons": False, "spans": []})
            slot["titles"] |= titles
            slot["has_lessons"] = slot["has_lessons"] or has_lessons
            slot["spans"].extend(spans or [])

    # الترم الأول
    t1 = os.path.join(root, "term1_index")
    manifest = {}
    mpath = os.path.join(t1, "_manifest.json")
    if os.path.exists(mpath):
        for b in json.load(open(mpath)):
            manifest[b["file"].replace(".pdf", ".json")] = b
    books_dir = os.path.join(t1, "books")
    if os.path.isdir(books_dir):
        for name in os.listdir(books_dir):
            if not name.endswith(".json"):
                continue
            data = json.load(open(os.path.join(books_dir, name)))
            meta = manifest.get(name, {})
            info = data.get("book", {}) if isinstance(data.get("book"), dict) else {}
            grade = info.get("grade") or meta.get("grade")
            if grade is None:
                m = re.match(r"g(\d+)_", name)
                grade = int(m.group(1)) if m else None
            subject = _subject_slug(info.get("subject_key"), info.get("subject_ar"),
                                    meta.get("subject"))
            titles, has_lessons, spans = _titles_in(data)
            add_book(grade, 1, subject, titles, has_lessons, spans)
            fname = info.get("file")
            if fname:
                entry = {"titles": titles, "has_lessons": has_lessons, "spans": spans}
                by_file[fname] = entry
                for alias in info.get("aliases") or []:
                    by_file[alias] = entry

    # الترم الثاني
    t2 = os.path.join(root, "term2_index")
    if os.path.isdir(t2):
        for name in os.listdir(t2):
            if not name.endswith(".json") or "_manifest" in name or name == "STATUS.md":
                continue
            data = json.load(open(os.path.join(t2, name)))
            grade = data.get("grade")
            if grade is None:
                m = re.match(r"g(\d+)_", name)
                grade = int(m.group(1)) if m else None
            subject = _subject_slug(data.get("subject"))
            titles, has_lessons, spans = _titles_in(data)
            add_book(grade, 2, subject, titles, has_lessons, spans)
            fname = data.get("book", {}).get("file") if isinstance(data.get("book"), dict) else None
            if fname:
                by_file[fname] = {"titles": titles, "has_lessons": has_lessons, "spans": spans}

    return books, merged, by_file


def _titles_in(book):
    """كل عنوان في فهرس الكتاب: أسماء الوحدات/الفصول وعناوينها، والشكل المدمج.

    الكتب بتكتب الوحدة ساعات «الوحدة الأولى» وعنوانها في خانة تانية، والبنك
    بيسجلهم مدمجين «الوحدة الأولى: الله ربي» — فبنضيف الشكلين.
    """
    out = set()

    def add(*parts):
        for p in parts:
            if p:
                n = norm(p)
                if n:
                    out.add(n)
        if len(parts) == 2 and all(parts):
            n = norm(f"{parts[0]}: {parts[1]}")
            if n:
                out.add(n)

    for unit in book.get("units", []) or []:
        head = (unit.get("unit") or unit.get("heading") or unit.get("name")
                or unit.get("unit_title"))
        title = unit.get("title") or unit.get("unit_title")
        add(head, title)
        for item in unit.get("items", []) or []:
            add(item.get("title"), item.get("concept"))
        for lesson in unit.get("lessons", []) or []:
            add(lesson.get("lesson"), lesson.get("title"))
            add(lesson.get("title"), lesson.get("name"))
    for chapter in book.get("chapters", []) or []:
        add(chapter.get("chapter"), chapter.get("title"))
        add(chapter.get("title"), chapter.get("name"))

    # هل الفهرس ده فيه مستوي الدروس جوه الوحدات؟ لو فصول بس، الدرس مش قابل للتحقق.
    has_lessons = any((unit.get("items") or unit.get("lessons"))
                      for unit in (book.get("units") or []))

    # مدى صفحات كل فصل/وحدة — عشان نتحقق من الدرس بمكانه لو الفهرس بلا دروس.
    spans = []
    chapters = book.get("chapters") or []
    for i, ch in enumerate(chapters):
        start = ch.get("page")
        if start is None:
            continue
        end = None
        for nxt in chapters[i + 1:]:
            if nxt.get("page"):
                end = nxt["page"]
                break
        names = [ch.get("chapter"), ch.get("title")]
        spans.append(([n for n in names if n], start, end if end else start + 40))
    for i, un in enumerate(book.get("units") or []):
        start = un.get("page")
        if start is None:
            continue
        end = None
        for nxt in (book.get("units") or [])[i + 1:]:
            if nxt.get("page"):
                end = nxt["page"]
                break
        names = [un.get("unit"), un.get("unit_title"), un.get("heading"), un.get("title")]
        spans.append(([n for n in names if n], start, end if end else start + 40))

    return {t for t in out if t}, has_lessons, spans


def in_index(title, pool):
    """العنوان موجود في الفهرس؟ مطابقة كاملة، أو واحد جوه التاني (بحد أدنى للحروف)."""
    if not title:
        return False
    if title in pool:
        return True
    if len(title) < 4:
        return False
    for candidate in pool:
        if len(candidate) >= 4 and (title in candidate or candidate in title):
            return True
    return False


# ---------- القواعد ----------
BOOK_QUESTION_PATTERNS = [
    (r"عدد\s+(الوحدات|الدروس|الصفحات|الفصول)", "عدد وحدات/دروس/صفحات"),
    (r"(في|فى)\s*أي\s+وحدة", "في أي وحدة يقع"),
    (r"(في|فى)\s*أي\s+صفحة", "في أي صفحة"),
    (r"ترتيب\s+(الدرس|الوحدة|الفصل)", "ترتيب درس/وحدة"),
    (r"(اسم|مين)\s+مؤلف", "اسم المؤلف"),
    (r"مؤلف\s+(النص|الكتاب|القصة|الشاعر)", "مؤلف النص"),
    (r"اسم\s+(الكتاب|الوحدة|الدرس)\s+", "اسم الكتاب/الوحدة"),
    (r"رقم\s+الصفحة", "رقم الصفحة"),
]
AMBIGUOUS_OPTIONS = ["كل ما سبق", "جميع ما سبق", "كل ما ذكر", "جميع ما ذكر",
                     "كل ما ورد", "جميع ما ورد"]


AR_STOP = {"في", "من", "على", "الى", "عن", "مع", "ال", "و", "او", "ثم",
           "الفصل", "الوحده", "الدرس", "الاول", "الثاني", "الثالث", "الرابع",
           "الخامس", "السادس", "السابع", "الثامن", "التاسع", "العاشر",
           "الحادي", "الثاني عشر", "جزء", "الجزء", "باب", "الباب"}


def content_words(text):
    """كلمات المحتوى بس: من غير أدوات ولا أرقام الفصول، ومن غير «ال» التعريف."""
    out = set()
    for w in norm(text).split():
        if not w or w.isdigit() or w in AR_STOP:
            continue
        if w.startswith("ال") and len(w) > 4:
            w = w[2:]
        if len(w) > 2:
            out.add(w)
    return out


def best_overlap(title, pool):
    """أكبر عدد كلمات محتوى مشتركة بين عنوان السؤال وأي عنوان في الفهرس."""
    mine = content_words(title)
    if not mine:
        return 0, None
    best, best_title = 0, None
    for candidate in pool:
        shared = len(mine & content_words(candidate))
        if shared > best:
            best, best_title = shared, candidate
    return best, best_title


def chapter_span(unit_title, book):
    """مدى صفحات الفصل/الوحدة اللي اسمها بيطابق الوحدة: (أول صفحة، أول صفحة اللي بعده)."""
    if not unit_title:
        return None
    target = norm(unit_title)
    for names, start, end in book.get("spans", []):
        normed = [norm(n) for n in names if n]
        if any(n and (n == target or (len(n) > 3 and (n in target or target in n)))
               for n in normed):
            return (start, end)
    return None


def classify_rule2(q, books, merged):
    """يرجّع (التصنيف، التفصيل) لسؤال فاشل في القاعدة ٢.

    التصنيفات:
      naming   — المحتوى موجود في الكتاب، الاسم بس مختلف (طبعة/تسمية)
      real     — مفيش أي فصل بالمحتوى ده في الكتاب
      no_link  — السؤال ملزوقش بكتاب أصلًا (بنك اللعبة القديمة)
    """
    unit, lesson = q.get("unit") or "", q.get("lesson") or ""
    if (q.get("source_kind") or "") == "live_game" or norm(unit) == norm("بنك اللعبة القديمة"):
        return "no_link", "مفيش ربط بكتاب (بنك اللعبة القديمة)"
    book = books.get((q.get("grade"), q.get("term"), q.get("subject_id")))
    pool = book["titles"] if book else merged.get((q.get("grade"), q.get("term")), set())
    if not pool:
        return "no_link", "مفيش فهرس للكتاب"
    shared_unit, hit_unit = best_overlap(unit, pool)
    shared_lesson, hit_lesson = best_overlap(lesson, pool)
    shared = max(shared_unit, shared_lesson)
    if shared >= 2:
        return "naming", f"المحتوى موجود باسم تاني: «{hit_unit or hit_lesson}»"
    return "real", "مفيش فصل/درس بالمحتوى ده في الكتاب"


def check(questions, books, merged, assess_weeks, assess_books, book_pages,
          student_books=None, pdf_by_name=None, by_file=None):
    defects = []            # (id, grade, term, subject, rule, reason)
    unverifiable = Counter()
    student_books = student_books or {}
    pdf_by_name = pdf_by_name or {}
    by_file = by_file or {}
    rule2_naming = []
    unver_rows = []
    rule2_classes = Counter()
    rule2_examples = {}
    per_rule = Counter()
    passed = 0
    for q in questions:
        qid = q["id"]
        grade = q.get("grade")
        term = q.get("term")
        subject = q.get("subject_id") or ""
        rules = []

        # ---- القاعدة ١: مصدر (كتاب + صفحة + الجملة) ----
        if not (q.get("source_book") or "").strip():
            rules.append((1, "مفيش اسم كتاب في المصدر"))
        elif q.get("source_page") is None:
            rules.append((1, "مفيش رقم صفحة"))
        elif not (q.get("explanation") or "").strip():
            # الخطة بتطلب الجملة اللي اتجاب منها السؤال؛ مكانها في البنك هو explanation.
            rules.append((1, "مفيش الجملة المصدر (explanation فاضي)"))

        # ---- القاعدة ٢: الدرس/الوحدة من المنهج ----
        kind = (q.get("source_kind") or "").strip()
        unit, lesson = norm(q.get("unit")), norm(q.get("lesson"))
        src_book = (q.get("source_book") or "").strip()
        book = by_file.get(src_book) or books.get((grade, term, subject))
        book_from_file = src_book in by_file
        pool_all = merged.get((grade, term), set())
        if kind == "assessment":
            # ١) التقييمات الأسبوعية: الملف موجود بالسفرة والصف والترم والأسبوع؟
            # lesson اتطبّق عليه norm (أ→ا)، فالمطابقة لازم تستحمل الشكلين.
            m = re.search(r"ال[اأ]?سبوع\s*(\d+)", lesson or "", re.UNICODE)
            weeks = assess_weeks.get((grade, term), set())
            if m and weeks:
                week = int(m.group(1))
                if week not in weeks:
                    unverifiable["rule2_week_file_missing"] += 1; unver_rows.append((q.get("id"), "rule2_week_file_missing"))
                # لو الأسبوع موجود، ده تحقق كامل: الكتاب والوحدة والأسبوع.
            else:
                # ٢) كتب تقييمات كاملة: بنتحقق من وجود الكتاب ورقم الصفحة جواه.
                book_key = None
                for (g, t, subj), path in assess_books.items():
                    if g == grade and t == term and subj[:4] == (subject or "")[:4]:
                        book_key = path
                        break
                pages = book_pages.get(book_key) if book_key else None
                if pages is None:
                    sb = student_books.get((q.get("source_book") or "").strip())
                    if sb and sb[0] == grade and sb[1] == term and sb[2][:4] == (subject or "")[:4]:
                        # السؤال مكتوب عليه «تقييمات» لكن مصدره كتاب التلميذ نفسه:
                        # بنتحقق منه كسؤال كتاب تلميذ بدل ما نعدّه «كتاب تقييمات ناقص».
                        unverifiable["kind_assessment_but_student_book"] += 1; unver_rows.append((q.get("id"), "kind_assessment_but_student_book"))
                        sb_pages = book_pages.get(sb[3])
                        sp = q.get("source_page")
                        if sb_pages is None:
                            unverifiable["rule2_student_book_pages_unknown"] += 1; unver_rows.append((q.get("id"), "rule2_student_book_pages_unknown"))
                        elif sp is None or not (1 <= sp <= sb_pages):
                            rules.append((2, f"صفحة المصدر بره كتاب التلميذ ({sp} من {sb_pages})"))
                        # درس/وحدة: مش بنقارن بفهرس ٢٠٢٦/٢٠٢٧ لأنه كتاب تاني خالص.
                    else:
                        unverifiable["rule2_assessment_book_missing"] += 1; unver_rows.append((q.get("id"), "rule2_assessment_book_missing"))
                elif q.get("source_page") is None or not (1 <= q["source_page"] <= pages):
                    rules.append((2, f"صفحة المصدر بره كتاب التقييمات ({q.get('source_page')} من {pages})"))
        elif (q.get("source_book") or "").strip() in pdf_by_name and kind != "assessment":
            # السؤال بيستشهد بملف PDF عندنا: أرقام الصفحات فيه قابلة للتحقق،
            # وفهرس الدروس مش لازم يكون موجود عشان نتحقق من الصفحة.
            path = pdf_by_name[q["source_book"].strip()]
            n = book_pages.get(path)
            sp = q.get("source_page")
            if n is None:
                unverifiable["rule2_pdf_pages_unknown"] += 1; unver_rows.append((q.get("id"), "rule2_pdf_pages_unknown"))
            elif sp is None:
                unverifiable["rule2_question_page_missing"] += 1; unver_rows.append((q.get("id"), "rule2_question_page_missing"))
            elif not (1 <= sp <= n):
                rules.append((2, f"صفحة المصدر بره الملف ({sp} من {n})"))
            else:
                unverifiable["rule2_page_checked_no_lesson_index"] += 1; unver_rows.append((q.get("id"), "rule2_page_checked_no_lesson_index"))
        elif src_book in EDITION_MISMATCH_BOOKS and not book_from_file:
            # الكتاب اللي السؤال بيستشهد بيه من طبعة ٢٠٢٥/٢٠٢٦، والفهرس عندنا
            # مبني على كتب ٢٠٢٦/٢٠٢٧: مقارنة الدرس/الوحدة مش على نفس الكتاب.
            unverifiable["rule2_edition_mismatch_index"] += 1; unver_rows.append((q.get("id"), "rule2_edition_mismatch_index"))
        elif book is None and not pool_all:
            unverifiable["rule2_no_book_index"] += 1; unver_rows.append((q.get("id"), "rule2_no_book_index"))
        else:
            pool = book["titles"] if book else pool_all
            missing = []
            if not unit:
                missing.append("وحدة فاضية")
            elif not (in_index(unit, pool) or in_index(unit, pool_all)):
                missing.append("الوحدة مش في فهرس الكتاب")
            if not lesson:
                missing.append("درس فاضي")
            elif book is not None and not book["has_lessons"]:
                # فهرس الكتاب فصول بس: بنتحقق من الدرس بمكانه — رقم الصفحة لازم
                # يقع جوه الفصل اللي اتطابق اسمه.
                span = chapter_span(unit, book)
                page = q.get("source_page")
                if span and page:
                    start, end = span
                    if not (start <= page < end):
                        rules.append((2, f"صفحة السؤال {page} بره الفصل ({start}–{end - 1})"))
                else:
                    unverifiable["rule2_lesson_index_missing"] += 1; unver_rows.append((q.get("id"), "rule2_lesson_index_missing"))
            elif not (in_index(lesson, pool) or lesson in unit or unit in lesson):
                # لو اسم الدرس هو نفس اسم الوحدة (زي «Division» جوه
                # «Chapter 3: Division») يبقى مش عيب.
                missing.append("الدرس مش في فهرس الكتاب")
            if missing:
                rules.append((2, " · ".join(missing)))
                kind2, detail = classify_rule2(q, books, merged)
                rule2_classes[kind2] += 1
                rule2_examples.setdefault(kind2, []).append((q["id"], q.get("grade"),
                                                             q.get("subject_id"), unit, detail))
                if kind2 == "naming":
                    rule2_naming.append({"question_id": q["id"], "grade": q.get("grade"),
                                         "term": q.get("term"), "subject": q.get("subject_id"),
                                         "unit": unit, "lesson": lesson,
                                         "book_title": detail})

        # ---- القاعدة ٣: مش سؤال عن الكتاب ----
        prompt = q.get("prompt") or ""
        for pattern, label in BOOK_QUESTION_PATTERNS:
            if re.search(pattern, prompt):
                rules.append((3, f"سؤال عن الكتاب: {label}"))
                break

        # ---- القاعدة ٤: إجابة واحدة ----
        options = q.get("options") or []
        if isinstance(options, str):
            try:
                options = json.loads(options)
            except Exception:
                options = []
        qkind = q.get("kind")
        if qkind == "written":
            # السؤال المكتوب مالهاش اختيارات بطبيعتها: القاعدة هنا إن ليها
            # إجابة نموذجية، مش إن فيها خيارات.
            answers = q.get("accepted_answers") or []
            if isinstance(answers, str):
                try:
                    answers = json.loads(answers)
                except Exception:
                    answers = [answers]
            if not [a for a in answers if str(a).strip()]:
                rules.append((4, "سؤال مكتوب من غير إجابة نموذجية"))
        else:
            idx = q.get("correct_index")
            if len(options) < 2:
                rules.append((4, f"اختيارات أقل من ٢ ({len(options)})"))
            if idx is None or not (0 <= idx < len(options)):
                rules.append((4, f"correct_index بره المدى ({idx})"))
            normed = [norm(o) for o in options if isinstance(o, str)]
            if len(set(normed)) != len(normed):
                rules.append((4, "اختيارين بنفس النص"))
            for o in options:
                if isinstance(o, str) and any(a in norm(o) for a in (norm(x) for x in AMBIGUOUS_OPTIONS)):
                    rules.append((4, "اختيار مبهم (كل ما سبق)"))
                    break
            accepted = q.get("accepted_indices") or []
            if isinstance(accepted, list) and len([a for a in accepted if a is not None]) > 1:
                rules.append((4, "أكتر من إجابة صحيحة (accepted_indices)"))

        if rules:
            for rule_no, _ in rules:
                per_rule[rule_no] += 1
            defects.append((qid, grade, term, subject, rules))
        else:
            passed += 1

    # ---- القاعدة ٥: التكرار بالمعنى في نفس الصف والمادة ----
    seen = {}
    dup_ids = set()
    for q in questions:
        key = (q.get("grade"), q.get("subject_id"), norm(q.get("prompt")))
        if not key[2]:
            continue
        if key in seen:
            dup_ids.add(q["id"])
        else:
            seen[key] = q["id"]
    for q in questions:
        if q["id"] in dup_ids:
            per_rule[5] += 1
            # لو السؤال كان عدّى قبل كده، بقى فاشل بسبب التكرار
            existing = next((d for d in defects if d[0] == q["id"]), None)
            if existing:
                existing[4].append((5, "مكرر بالمعنى في نفس الصف والمادة"))
            else:
                defects.append((q["id"], q.get("grade"), q.get("term"),
                                q.get("subject_id") or "", [(5, "مكرر بالمعنى في نفس الصف والمادة")]))

    # السؤال اللي عدّى القواعد ١–٤ وممكن يكون اتكشف مكرر في التمريرة التانية
    # بيتحسب فاشل بس، مش في الاتنين. عشان كده passed بيتحسب من الآخر:
    # عدد الأسئلة اللي ملهاش أي عيب = الإجمالي − الفاشل.
    failed = len(defects)
    passed = len({q["id"] for q in questions}) - failed
    return (defects, per_rule, unverifiable, passed, failed, rule2_classes,
            rule2_examples, rule2_naming, unver_rows)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default="/tmp/pack_v99.json")
    ap.add_argument("--pack-file", default=None)
    ap.add_argument("--out", default="docs/bank-quality")
    args = ap.parse_args()

    data = fetch_pack(args.cache, args.pack_file)
    questions = data["questions"]
    pack = data["pack"]
    books, merged, by_file = load_index()
    assess_weeks, assess_books, student_books, pdf_by_name = load_assessment_registry()
    book_pages = {path: pdf_pages(path) for path in assess_books.values()}
    book_pages.update({sb[3]: pdf_pages(sb[3]) for sb in student_books.values()})

    (defects, per_rule, unverifiable, passed, failed,
     rule2_classes, rule2_examples, rule2_naming, unver_rows) = check(questions, books, merged,
                                            assess_weeks, assess_books, book_pages,
                                            student_books, pdf_by_name, by_file)

    by_grade = Counter()
    by_subject = Counter()
    by_grade_subject = Counter()
    for qid, grade, term, subject, rules in defects:
        by_grade[grade] += 1
        by_subject[subject] += 1
        by_grade_subject[(grade, subject)] += 1

    total = len(questions)
    report = {
        "pack": pack,
        "total_questions": total,
        "passed": passed,
        "failed": failed,
        "pass_rate": round(100.0 * passed / total, 2) if total else 0,
        "per_rule": {str(k): v for k, v in sorted(per_rule.items())},
        "unverifiable": dict(unverifiable),
        "assessment_registry": {"weeks_books": len(assess_weeks), "full_books": len(assess_books),
                                "student_books": {k: list(v[:3]) for k, v in student_books.items()}},
        "rule2_classes": dict(rule2_classes),
        "rule2_examples": {k: v[:5] for k, v in rule2_examples.items()},
        "defects_by_grade": {str(k): v for k, v in sorted(by_grade.items(), key=lambda x: (x[0] is None, x[0]))},
        "defects_by_subject": dict(sorted(by_subject.items(), key=lambda x: -x[1])),
        "defects_by_grade_subject": {f"{g}|{s}": v for (g, s), v in sorted(by_grade_subject.items())},
        "index_coverage": {f"{g}|{t}": len(v) for (g, t), v in sorted(merged.items())},
        "index_books": {f"{g}|{t}|{s}": len(v["titles"]) for (g, t, s), v in sorted(books.items())},
    }

    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "rule2-naming.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["question_id", "grade", "term", "subject",
                                          "unit", "lesson", "book_title"])
        w.writeheader()
        w.writerows(rule2_naming)
    json.dump(report, open(os.path.join(args.out, "report.json"), "w"),
              ensure_ascii=False, indent=2)

    with open(os.path.join(args.out, "unverifiable.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "bucket"])
        w.writerows(unver_rows)
    with open(os.path.join(args.out, "outcomes.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "grade", "term", "subject", "rules", "status"])
        per_q = {}
        for qid, _g, _t, _s, rr in defects:
            per_q.setdefault(qid, set()).update(r for r, _ in rr)
        for q in questions:
            rs = sorted(per_q.get(q["id"], set()))
            w.writerow([q["id"], q.get("grade"), q.get("term"), q.get("subject_id"),
                        "|".join(str(r) for r in rs),
                        "failed" if rs else "passed"])
    with open(os.path.join(args.out, "defects.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["question_id", "grade", "term", "subject", "rule", "reason"])
        for qid, grade, term, subject, rules in sorted(defects, key=lambda d: str(d[0])):
            for rule_no, reason in rules:
                w.writerow([qid, grade, term, subject, rule_no, reason])

    # تحقق داخلي: لازم مجموع العدّادين يساوي عدد الأسئلة بالحرف.
    if passed + failed != total:
        raise SystemExit(f"تعارض في العدّ: {passed} + {failed} != {total}")

    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    sys.exit(main())
